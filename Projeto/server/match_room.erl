-module(match_room).
-export([start/2, init/2, physics_tick/1]).

-define(TICK, 33).  % ~30 FPS

% ===============================
% Constantes da Arena (fronteira)
% % =============================
-define(MIN_X, 40).
-define(MAX_X, 560).   % 600 - 40
-define(MIN_Y, 40).
-define(MAX_Y, 410).   % 450 - 40


% =========================
% Estrutura do Estado
% =========================
% State = #{
%   players => Map{Socket => {user, x, y, angle, mass, vx, vy, angular_velocity, captures}},
%   objects => List[{type, x, y, mass}]
% }


% =========================
% Protocolo com clientes
% =========================
% GAME_STATE
% PLAYER <user> <x> <y> <angle> <mass>
% PLAYER <user2> <x> <y> <angle> <mass>
% OBJECT food <x> <y> <size>
% OBJECT poison <x> <y> <size>
% END_STATE



% =========================
% Iniciar Match
% =========================
start(Players, GameManager) ->
    % Cria o processo do mactg qur vai simular o jogo
    spawn(?MODULE, init, [Players, GameManager]).



% =========================
% Inicialização (setup)
% =========================
init(Players, GameManager) ->

    io:format("Match iniciado com jogadores: ~p~n", [Players]),

    % Criar estado inicial com todos os players e sem objetos
    State = init_state(Players),

    % Primeiro tick e timer de 2 minutos
    erlang:send_after(?TICK, self(), tick),
    erlang:send_after(120000, self(), match_end), % Timer
    loop(State, GameManager).



% =========================
% Estado Inicial
% =========================
init_state(Players) ->
    % Todos os players começam com massa 100, sem kills
    PlayerMap = create_players(Players, 0, #{}),
    #{players => PlayerMap, objects => []}.


% === Inicializar cada player com posição, velocidades e captures ===
create_players([], _Index, Acc) -> Acc;
create_players([{_Pid, Socket, User} | Rest], Index, Acc) ->

    Player = #{
        user => User,
        x => 100.0 + (150.0 * Index),
        y => 200.0,
        angle => 0.0,
        mass => 100.0,

        vx => 0.0,
        vy => 0.0,
        angular_velocity => 0.0,
        captures => 0  % Inicializa kills em 0
    },
    create_players(Rest, Index + 1, Acc#{Socket => Player}).



% =========================
% Loop Principal
% =========================
loop(State, GameManager) ->
    receive

        % ===========================
        % Input do cliente (movimento)
        % ===========================

        {input, Socket, "LEFT"} ->
            NewState = turn_left(Socket, State),
            loop(NewState, GameManager);

        {input, Socket, "RIGHT"} ->
            NewState = turn_right(Socket, State),
            loop(NewState, GameManager);

        {input, Socket, "FORWARD"} ->
            NewState = move_forward(Socket, State),
            loop(NewState, GameManager);


        % =====================
        % Tick do jogo
        % =====================
        tick ->
            NewState = physics_tick(State),
            send_state(NewState),

            erlang:send_after(?TICK, self(), tick),

            loop(NewState, GameManager);


        % =====================
        % Parar macth
        % =====================
        {stop, Reason} ->

            GameManager ! {match_ended, self()},

            io:format("Match terminou: ~p~n", [Reason]),

            ok;


        % ==============================
        % Encerar macth: timer 2 minutos
        % ==============================
        match_end ->

            Winner = determine_winner(State),
            send_match_end(State, Winner),

            RankedPlayers = get_ranked_players(State),

            % Enviar scores de todos os jogadores com kills para o lobby (com massa para desempate)
            lists:foreach(fun({User, Kills, Mass}) ->
                lobby_manager ! {match_won, User, Kills, Mass}
            end, RankedPlayers),
            
            % Avisa o game_manager que esta sala fechou
            GameManager ! {match_ended, self()},
            io:format("O tempo acabou! Winner: ~p, Ranking: ~p~n", [Winner, RankedPlayers]),

            ok;

        _ ->
            loop(State, GameManager)
    end.



% =========================
% Determinar Vencedor
% =========================
determine_winner(State) ->
    Players = maps:get(players, State),

    case maps:size(Players) of

        0 -> {"Ninguem", 0.0}; % Morreram todos!

        _ ->
            % Descobre o jogador com mais kills (captures) -> é o que vence
            maps:fold(fun(_Socket, P, {BestUser, MaxCaptures}) ->
                Captures = maps:get(captures, P, 0),
                if Captures > MaxCaptures -> {maps:get(user,P), Captures};
                    true -> {BestUser, MaxCaptures}
                end
            end, {"", 0.0}, Players)
    end.


% === Enviar mensagem de fim de mathc aos clientes ===
send_match_end(State, {Winner, Kills}) ->
    PlayersMap = maps:get(players, State),

    Msg = io_lib:format("MATCH_END Vencedor: ~s com ~p kills!\n", [Winner, Kills]),

    maps:foreach(fun(Socket, _P) ->
        gen_tcp:send(Socket, list_to_binary(Msg))
    end, PlayersMap).



% ====================================
% Física do Jogo
% ------------------------------------
% -> a cada tick: atualizar posições, 
%  velocidades, colisões e objetos
% ====================================
physics_tick(State) ->
    Players = maps:get(players, State),

    % Atualizar posição, velocidade e ângulo de cada player
    NewPlayers = maps:map(fun(_, P) ->

        X = maps:get(x, P),
        Y = maps:get(y, P),

        VX = maps:get(vx, P, 0),
        VY = maps:get(vy, P, 0),

        AV = maps:get(angular_velocity, P, 0),
        Angle = maps:get(angle, P),

        Mass = maps:get(mass, P),
        R = math:sqrt(Mass) * 2,


        % Aplicar movimento
        NX = X + VX,
        NY = Y + VY,
        NA = Angle + AV,


        % Colisões com paredes
        {FX, NewVX} =
            if
                NX - R < ?MIN_X -> {?MIN_X + R, 0.0};  % parede esquerda: anula vx, mantém vy
                NX + R > ?MAX_X -> {?MAX_X - R, 0.0};  % parede direita: anula vx, mantém vy
                true -> {NX, VX}
            end,

        {FY, NewVY} =
            if
                NY - R < ?MIN_Y -> {?MIN_Y + R, VY};  % parede de cima: mantém vx, anula vy
                NY + R > ?MAX_Y -> {?MAX_Y - R, VY};  % parede de baixo: mantém vx, anula vy
                true -> {NY, VY}
            end,


        % Aplicar atrito, reduzimos gradualmente a velocidade a cada tick
        P#{
            x := FX,
            y := FY,
            angle := NA,

            vx := NewVX * 0.95,
            vy := NewVY * 0.95,
            angular_velocity := AV * 0.75
        }

    end, Players),


    % Processar colisões em ordem: objetos, depois player vs player
    StateMove = State#{players := NewPlayers},
    StateObjCol = handle_collisions(StateMove),
    StatePvP = handle_player_collisions(StateObjCol),
    

    % Garantir sempre uma comida menor que o menor player
    FinalObjects0 = spawn_objects(StatePvP),
    FinalObjects = ensure_small_food(StatePvP, FinalObjects0),

    StatePvP#{objects := FinalObjects}.



% ===========================
% Enviar estado aos clientes
% ===========================
send_state(State) ->
    PlayersMap = maps:get(players, State),

    Msg = build_state_message(State),

    maps:foreach(fun(Socket, _Player) ->
        gen_tcp:send(Socket, Msg)
    end, PlayersMap).



% === Construir bloco 'GAME_STATE' com playes e objetos
build_state_message(State) ->
    PlayersMap = maps:get(players, State),
    Objects = maps:get(objects, State),

    Header = "GAME_STATE\n",

    % Converter cada player para linha "PLAYER user x y angle mass"
    PlayerLines =
        maps:fold(
            fun(_Socket, P, Acc) ->

                % garantir que username é string
                User = case maps:get(user, P) of
                    U when is_list(U) -> U;
                    U when is_binary(U) -> binary_to_list(U)
                end,

                Line = io_lib:format(
                    "PLAYER ~s ~.1f ~.1f ~.1f ~.1f\n",
                    [
                        User,
                        maps:get(x, P),
                        maps:get(y, P),
                        maps:get(angle, P),
                        maps:get(mass, P)
                        
                    ]
                ),
                [Line | Acc] 

            end,
            [],
            PlayersMap
        ),

    
    % Converter cada objeto para linha "OBJECT type x y mass"
    ObjectLines =
        lists:map(fun(Obj) ->
            io_lib:format(
                "OBJECT ~s ~.1f ~.1f ~.1f\n",
                [
                    maps:get(type, Obj),
                    maps:get(x, Obj),
                    maps:get(y, Obj),
                    maps:get(mass, Obj)
                ]
            )
        end, Objects),
    End = "END_STATE\n",

    iolist_to_binary([Header, lists:reverse(PlayerLines), lists:flatten(ObjectLines), End]).



% =======================
% Controle de Movimento
% =======================

% === Virar à esquerda: aumentar velocidade angular negativa ===
turn_left(Socket, State) ->
    update_player(Socket, fun(P) ->
        % forca de torque constante (quando a massa ficava muito grande, era praticamente impossivel virar)
        AV = maps:get(angular_velocity, P, 0.0),
        P#{angular_velocity := AV - 0.03} %
    end, State).


% === Virar à direita: aumentar velocidade angular positiva ===
turn_right(Socket, State) ->
    update_player(Socket, fun(P) ->
        AV = maps:get(angular_velocity, P, 0.0),
        P#{angular_velocity := AV + 0.03}
    end, State).


% === Mover para a frente: aplicar força na direção do angulo ===
move_forward(Socket, State) ->

    update_player(Socket, fun(P) ->

        Force = 20.0, % Força constante
        Mass = maps:get(mass, P),

        Angle = maps:get(angle, P),

        VX = maps:get(vx, P,0),
        VY = maps:get(vy, P,0), 

        % a força aplicada é proporcional à massa para que jogadores maiores sejam mais difíceis de acelerar
        % Aceleração = Força / Massa
        AX = (Force / Mass) * math:cos(Angle),
        AY = (Force / Mass) * math:sin(Angle),

        P#{
            vx := VX + AX, 
            vy := VY + AY
            }

    end, State).


% --- Auxiliar: atualizar um playres específico ---
update_player(Socket, Fun, State) ->
    Players = maps:get(players, State),
    Player = maps:get(Socket, Players),
    NewPlayer = Fun(Player),
    NewPlayers = maps:put(Socket, NewPlayer, Players),
    State#{players := NewPlayers}.



% ======================
% Cálculos Geométricos
% ======================

% === Radius ===
radius(Mass) ->
    math:sqrt(Mass) * 2.


% === Distância euclidiana entre players e objetos ===
distance(P, Obj) ->
    PX = maps:get(x, P),
    PY = maps:get(y, P),

    OX = maps:get(x, Obj),
    OY = maps:get(y, Obj),

    math:sqrt(math:pow(PX - OX, 2) + math:pow(PY - OY, 2)).



% ==========================
% Colisão Playres vs Objeto
% ==========================

% === Verificar se o playes colidiu com um objeto
collides(P, Obj) ->

    PR = radius(maps:get(mass, P)),
    OR = radius(maps:get(mass, Obj)),

    Dist = distance(P, Obj),


    % - objetos venenosos colidem com qualquer sobreposição (Dist <= PR + OR)
    % - objetos comestíveis requerem sobreposição completa (Dist + OR <= PR)

    case maps:get(type, Obj) of
        "poison" -> 
            % Poision: colisão mais permissiva (o jogador pode só tocar para ser afetado)
            Dist =< (PR + OR);

        "food" ->
            % Food: colisão mais precisa (o jogador tem que "envolver" o objeto para comer)
            Dist + OR =< PR; 
        _ ->
            false
    end.


% === Encontrar o player mais próximo que colidiu com um objeto ===
find_closest_collision(PlayersMap, Obj) ->
    PlayersList = maps:to_list(PlayersMap),

    lists:foldl(fun({Socket, P}, Acc) ->
        case collides(P, Obj) of
            false ->
                Acc;

            true ->
                D = distance(P, Obj),

                case Acc of
                    none ->
                        {Socket, P, D};

                    {_, _, BestD} ->
                        if
                            D < BestD -> {Socket, P, D};
                            true -> Acc
                        end
                end
        end
    end, none, PlayersList).


% === Processa todas as colisões entre players e objetos ===
handle_collisions(State) ->
    Players = maps:get(players, State),
    Objects = maps:get(objects, State),

    % Para cada objeto, verificar se algum player o tocou
    {NewPlayers, RemainingObjects} = lists:foldl(fun(Obj, {PAcc, OAcc}) ->
        case find_closest_collision(PAcc, Obj) of
            none ->
                {PAcc, [Obj | OAcc]};

            {Socket, P, _Dist} ->
                CurrentMassPlayer = maps:get(mass, P),
                MassObj = maps:get(mass, Obj),

                case maps:get(type, Obj) of

                    "poison" -> 
                        % Poision: jogador perde massa, mas o objeto não é removido (pode ser tocado por outros jogadores)
                        %   -> max para evitar massa negativa ou muito pequena, pode ser ajustado mais tarde
                        NewMass = max(50.0, CurrentMassPlayer - MassObj),
                        UpdatedPlayer = P#{mass := NewMass},
                        {PAcc#{Socket := UpdatedPlayer}, OAcc};

                    "food"   -> 
                        % Food: se player é grande o suficiente, come
                        if 
                            (CurrentMassPlayer > MassObj) -> %consome e o objeto desaparece
                                NewMass = CurrentMassPlayer + MassObj,
                                UpdatedPlayer = P#{mass := NewMass},
                                {PAcc#{Socket := UpdatedPlayer}, OAcc};

                            true ->
                                {PAcc, [Obj | OAcc]}
                        end;
                    _ -> 
                        {PAcc, [Obj | OAcc]}
                end
        end
    end, {Players, []}, Objects),

    State#{players := NewPlayers, objects := RemainingObjects}.




% ================================================
% Colisões Player vs Player (Canibalismo)
% ------------------------------------------------
% -> Se um player é 10% maior que outro e colidem, 
% o maior come o menor
% ================================================

% === Iniciar verificação de colisões entre todos os players ===
handle_player_collisions(State) ->
    Players = maps:get(players, State),
    PlayerKeys = maps:keys(Players),
    NewPlayers = check_pvp(PlayerKeys, Players),
    State#{players := NewPlayers}.


% === Percorrer recursivamente cada player e testar colisão com todos os outros ===
check_pvp([], Players) -> Players;
check_pvp([K1 | Rest], Players) ->
    case maps:is_key(K1, Players) of

        false -> 
            % Player já foi comido em outra colisão
            check_pvp(Rest, Players); 

        true ->
            % Verificar colisão com todos os outros players
            NewPlayers = lists:foldl(fun(K2, AccPlayers) ->
                case {maps:is_key(K1, AccPlayers), maps:is_key(K2, AccPlayers)} of
                    {true, true} ->
                        P1 = maps:get(K1, AccPlayers),
                        P2 = maps:get(K2, AccPlayers),
                        resolve_pvp(K1, P1, K2, P2, AccPlayers);
                    _ -> AccPlayers
                end
            end, Players, Rest),
            check_pvp(Rest, NewPlayers)
    end.


% === Resolver colisão PvP: o maior come 10% do menor se sobreposição ===
resolve_pvp(K1, P1, K2, P2, Players) ->
    Dist = distance(P1, P2),
    R1 = radius(maps:get(mass, P1)),
    R2 = radius(maps:get(mass, P2)),
    M1 = maps:get(mass, P1),
    M2 = maps:get(mass, P2),

    % Verifica se as duas bolas estão a sobrepor se
    if Dist + R1 < R2 orelse Dist + R2 < R1 ->

        % Massa do maior >= Massa do menor * 1.10
        if
            M1 >= M2 * 1.10 -> % P1 come P2
                io:format("~s capturou ~s!~n", [maps:get(user, P1), maps:get(user, P2)]),
                
                % P1 ganha 1/4 da massa e adicionamos 1 ponto às captures
                Captures1 = maps:get(captures, P1, 0),
        
                UpdatedP1 = P1#{mass := M1 + (M2 * 0.25), captures => Captures1 + 1},
                
                NewMassP2 = max(50.0, M2 - (M2 * 0.25)), % para evitar massa negativa ou muito pequena
                UpdatedP2 = respawn_player(P2#{mass := NewMassP2}), % O jogador menor perde 1/4 da massa para o maior

                % Atualiza ambos no mapa de jogadores
                PMap1 = maps:put(K1, UpdatedP1, Players),
                maps:put(K2, UpdatedP2, PMap1);
            
            M2 >= M1 * 1.10 -> % P2 come P1
                io:format("~s capturou ~s!~n", [maps:get(user, P2), maps:get(user, P1)]),
                
                Captures2 = maps:get(captures, P2, 0),
                UpdatedP2 = P2#{mass := M2 + (M1 * 0.25), captures => Captures2 + 1},
                
                NewMassP1 = max(50.0, M1 - (M1 * 0.25)), % para evitar massa negativa ou muito pequena
                UpdatedP1 = respawn_player(P1#{mass := NewMassP1}), % O jogador menor perde 1/4 da massa para o maior
                
                PMap2 = maps:put(K2, UpdatedP2, Players),
                maps:put(K1, UpdatedP1, PMap2);
            
            true ->
                Players % Mesmo tamanho ou < 10%
        end;
    true ->
        Players
    end.


% === Respawnar player: reset de posição e velocidade ===
respawn_player(P) ->
    P#{
        x := float(?MIN_X + rand:uniform(?MAX_X - ?MIN_X)),
        y := float(?MIN_Y + rand:uniform(?MAX_Y - ?MIN_Y)),

        %mass := 100.0,
        vx := 0.0,
        vy := 0.0,
        angular_velocity := 0.0
    }.




% =============================
% Gerador Dinâmico de Objectos
% =============================

% === Manter sempre 10 objetos na arena (comida e veneno) ===
spawn_objects(State) ->
    Objects = maps:get(objects, State),

    NumToSpawn = 10 - length(Objects), % Sempre 10 objetos na arena

    if NumToSpawn > 0 ->
        Objects ++ generate_n_objects(NumToSpawn, State, Objects, []);
       true ->
        Objects
    end.


% === Gerar N objetos aleatórios ===
generate_n_objects(0, _State, _ExistingObjects, Acc) -> Acc;
generate_n_objects(N, State, Existing, Acc) ->

    Players = maps:get(players, State),
    MinMass = min_player_mass(Players),

    % Para ver se já existe uma comida menor que o menor jogador
    HasSmallFood = has_food_smaller_than_smallest_player(Existing, MinMass),  
    

    % 80% de chance de gerar comida e 20% de gerar veneno
    RandType = rand:uniform(10),
    Type = if RandType > 2 -> "food"; true -> "poison" end,


    Mass =
        case Type of
            "food" ->
                if HasSmallFood -> 
                    float(10 + rand:uniform(30)); % se já existir uma comida menor que o menor jogador, gera uma comida de tamanho normal
                   true ->
                    generate_food_mass(MinMass) % se não existir, gera uma comida menor que o tamanho do menor jogador
                end;
            "poison" ->
                float(20 + rand:uniform(30))
        end,


    % Posição aleatória dentro dos limites
    R = math:sqrt(Mass) * 2,

    MaxX = max(1, trunc(?MAX_X - ?MIN_X - 2*R)),
    MaxY = max(1, trunc(?MAX_Y - ?MIN_Y - 2*R)),

    X = ?MIN_X + R + rand:uniform(MaxX),
    Y = ?MIN_Y + R + rand:uniform(MaxY),


    Obj = #{type => Type, x => float(X), y => float(Y), mass => Mass},
    NewExisting = [Obj | Existing],
    generate_n_objects(N - 1, State, NewExisting, [Obj | Acc]).


    
% =========================
% Helpers
% =========================

% === Encontrar mass do player mais pequeno ===
min_player_mass(Players) ->
    case maps:size(Players) of
        0 -> 100.0;
        _ ->
            Masses = [maps:get(mass, P) || {_Socket, P} <- maps:to_list(Players)],
            lists:min(Masses)
    end.


% === Gerar massa de comida: sempre menor que o player mais pequeno ===
generate_food_mass(MinMass) ->
    Max = trunc(max(1.0, MinMass - 1.0)),
    if Max >= 1 ->
        float(rand:uniform(Max));
       true ->
        1.0
    end.


% === Garantir que existe sempre uma comida menor que o player mais pequeno === 
ensure_small_food(State, Objects) ->
    Players = maps:get(players, State),
    MinMass = min_player_mass(Players),
    HasSmall = has_food_smaller_than_smallest_player(Objects, MinMass),

    if HasSmall ->
            Objects;
       true ->
            SmallFood = spawn_small_food(Players),
            replace_one_object(Objects, SmallFood)
    end.


% === Verificar se existe comida menor que a massa dada ==
has_food_smaller_than_smallest_player(Objects, MinMass) ->
    lists:any(fun(Obj) ->
        maps:get(type, Obj) == "food" andalso maps:get(mass, Obj) < MinMass
    end, Objects).


% === Spawnar uma comida pequena (menor que o player mais pequeno) ==
spawn_small_food(Players) ->
    MinMass = min_player_mass(Players),
    Mass = generate_food_mass(MinMass),
    
    R = math:sqrt(Mass) * 2,

    MaxX = max(1, trunc(?MAX_X - ?MIN_X - 2*R)),
    MaxY = max(1, trunc(?MAX_Y - ?MIN_Y - 2*R)),

    X = ?MIN_X + R + rand:uniform(MaxX),
    Y = ?MIN_Y + R + rand:uniform(MaxY),
    #{type => "food", x => float(X), y => float(Y), mass => Mass}.


% === Substituir um objeto food por outro (para garantir pequeno) ===
replace_one_object(Objects, NewFood) ->
    case lists:partition(fun(Obj) -> maps:get(type, Obj) == "food" end, Objects) of
        {[_FirstFood | RestFood], RestOther} ->
            [NewFood | RestFood] ++ RestOther;
        {[], [_ | Rest]} ->
            [NewFood | Rest]
    end.



% ==============================================
%  Atualizar Ranking e Scores
% ==============================================

% === Obter todos os players com kills > 0, ordenados por kills DESC (massa como desempate) ===
get_ranked_players(State) ->
    Players = maps:get(players, State),
    PlayersList = maps:to_list(Players),

    % Filtrar jogadores com captures > 0
    WithCaptures = lists:filter(fun({_Socket, P}) ->
        maps:get(captures, P, 0) > 0
    end, PlayersList),

    % Ordenar por captures DESC, depois por massa DESC (desempate)
    Sorted = lists:sort(fun({_S1, P1}, {_S2, P2}) ->
        C1 = maps:get(captures, P1, 0),
        C2 = maps:get(captures, P2, 0),
        M1 = maps:get(mass, P1, 0.0),
        M2 = maps:get(mass, P2, 0.0),
        if C1 > C2 -> true;
           C1 < C2 -> false;
           true -> M1 > M2  % desempate por massa
        end
    end, WithCaptures),

    % Retornar lista de {User, Kills, Mass}
    lists:map(fun({_Socket, P}) ->
        {maps:get(user, P), maps:get(captures, P, 0), maps:get(mass, P)}
    end, Sorted).