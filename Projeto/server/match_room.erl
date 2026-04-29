-module(match_room).
-export([start/2, init/2, physics_tick/1]).

-define(TICK, 33).  % ~30 FPS

%fronteira da arena
-define(MIN_X, 40).
-define(MAX_X, 560).   % 600 - 40
-define(MIN_Y, 40).
-define(MAX_Y, 410).   % 450 - 40

% Players = [{Pid, Socket, Username}, ...]
% GameManager = PID do processo game_manager
% 
% GAME_STATE
% PLAYER <user> <x> <y> <angle> <mass>
% PLAYER <user2> <x> <y> <angle> <mass>
% OBJECT food <x> <y> <size>
% OBJECT poison <x> <y> <size>
% END_STATE

% =========================
% START
% =========================
start(Players, GameManager) ->
    spawn(?MODULE, init, [Players, GameManager]).


% =========================
% INIT
% =========================
init(Players, GameManager) ->

    io:format("Match iniciado com jogadores: ~p~n", [Players]),

    State = init_state(Players),

    % Primeiro tick
    erlang:send_after(?TICK, self(), tick),

    loop(State, GameManager).


% =========================
% ESTADO INICIAL
% =========================
init_state(Players) ->
    PlayerMap = create_players(Players, 0, #{}),
    #{players => PlayerMap, objects => create_test_objects()}.

%exemplo para testar colisões (FALTA GERAR OBJETOS DINAMICAMENTE)
create_test_objects() ->
    [
        #{type => "food", x => 200.0, y => 200.0, mass => 30.0},
        #{type => "food", x => 350.0, y => 300.0, mass => 150.0},
        #{type => "food", x => 500.0, y => 150.0, mass => 50.0},
        #{type => "food", x => 300.0, y => 80.0, mass => 120.0},
        #{type => "food", x => 120.0, y => 350.0, mass => 120.0},

        #{type => "poison", x => 180.0, y => 250.0, mass => 50.0},
        #{type => "poison", x => 100.0, y => 100.0, mass => 50.0},
        #{type => "poison", x => 400.0, y => 400.0, mass => 30.0},
        #{type => "poison", x => 400.0, y => 90.0, mass => 150.0},
        #{type => "poison", x => 80.0, y => 120.0, mass => 25.0}
    ].

create_players([], _Index, Acc) ->
    Acc;

create_players([{_Pid, Socket, User} | Rest], Index, Acc) ->

    Player = #{
        user => User,
        x => 100.0 + (150.0 * Index),
        y => 200.0,
        angle => 0.0,
        mass => 100.0,

        vx => 0.0,
        vy => 0.0,
        angular_velocity => 0.0
    },

    create_players(Rest, Index + 1, Acc#{Socket => Player}).


% =========================
% LOOP PRINCIPAL
% =========================
loop(State, GameManager) ->
    receive

        % =====================
        % INPUT DO CLIENTE (movimento)
        % =====================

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
        % TICK DO JOGO
        % =====================
        tick ->
            NewState = physics_tick(State),
            send_state(NewState),

            erlang:send_after(?TICK, self(), tick),

            loop(NewState, GameManager);

        % =====================
        % TERMINAR PARTIDA
        % =====================
        {stop, Reason} ->

            GameManager ! {match_ended, self()},

            io:format("Match terminou: ~p~n", [Reason]),

            ok;

        _ ->
            loop(State, GameManager)
    end.

% aqui é onde a física do jogo acontece: atualiza posições, velocidades, e trata colisões
physics_tick(State) ->
    Players = maps:get(players, State),

    NewPlayers = maps:map(fun(_, P) ->

        X = maps:get(x, P),
        Y = maps:get(y, P),

        VX = maps:get(vx, P, 0),
        VY = maps:get(vy, P, 0),

        AV = maps:get(angular_velocity, P, 0),
        Angle = maps:get(angle, P),

        Mass = maps:get(mass, P),
        R = math:sqrt(Mass) * 2,

        %% movimento
        NX = X + VX,
        NY = Y + VY,
        NA = Angle + AV,

        %% colisão com paredes
        FX =
            if
                NX - R < ?MIN_X -> ?MIN_X + R;
                NX + R > ?MAX_X -> ?MAX_X - R;
                true -> NX
            end,

        FY =
            if
                NY - R < ?MIN_Y -> ?MIN_Y + R;
                NY + R > ?MAX_Y -> ?MAX_Y - R;
                true -> NY
            end,
        % para simular atrito, reduzimos gradualmente a velocidade a cada tick
        P#{
            x := FX,
            y := FY,
            angle := NA,

            vx := VX * 0.95,
            vy := VY * 0.95,
            angular_velocity := AV * 0.75
        }

    end, Players),

    NewState = State#{players := NewPlayers},
    handle_collisions(NewState).


% =========================
% ENVIAR ESTADO
% =========================
send_state(State) ->
    PlayersMap = maps:get(players, State),

    Msg = build_state_message(State),

    maps:foreach(fun(Socket, _Player) ->
        gen_tcp:send(Socket, Msg)
    end, PlayersMap).


% =========================
% CONSTRUIR MENSAGEM
% =========================
%agora também inclui os objetos no estado
build_state_message(State) ->
    PlayersMap = maps:get(players, State),
    Objects = maps:get(objects, State),

    Header = "GAME_STATE\n",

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

    %ObjectLines = [],  % ainda não há objetos no Passo 2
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

% vira o player para a esquerda (aumenta a velocidade angular negativa)
turn_left(Socket, State) ->
    update_player(Socket, fun(P) ->
        Torque = 2.0,% força de torque aplicada para virar (pode ser ajustada para mais ou menos responsividade)
        Mass = maps:get(mass, P),

        AV = maps:get(angular_velocity, P,0),
        P#{angular_velocity := AV - Torque / Mass}
    end, State).

% vira o player para a direita (aumenta a velocidade angular positiva)
turn_right(Socket, State) ->
    update_player(Socket, fun(P) ->
        Torque = 2.0,% força de torque aplicada para virar (pode ser ajustada para mais ou menos responsividade)
        Mass = maps:get(mass, P),
        AV = maps:get(angular_velocity, P,0),
        %proporcional à massa para que jogadores maiores sejam mais difíceis de virar
        P#{angular_velocity := AV + Torque / Mass}
    end, State).

% move o player para a frente (aplica uma força na direção do ângulo atual)
move_forward(Socket, State) ->
    update_player(Socket, fun(P) ->

        Force = 20.0,%tambem pode ser ajustada para mais ou menos responsividade
        Mass = maps:get(mass, P),

        Angle = maps:get(angle, P),

        VX = maps:get(vx, P,0),
        VY = maps:get(vy, P,0), 

        %a força aplicada é proporcional à massa para que jogadores maiores sejam mais difíceis de acelerar
        AX = (Force / Mass) * math:cos(Angle),
        AY = (Force / Mass) * math:sin(Angle),

        P#{
            vx := VX + AX, 
            vy := VY + AY
            }

    end, State).

%função auxiliar para atualizar um player específico no estados
update_player(Socket, Fun, State) ->
    Players = maps:get(players, State),
    Player = maps:get(Socket, Players),
    NewPlayer = Fun(Player),
    NewPlayers = maps:put(Socket, NewPlayer, Players),
    State#{players := NewPlayers}.

radius(Mass) ->
    math:sqrt(Mass) * 2.

%calcula a distancia entre um player e um objeto 
%(usada para escolher o mais próximo em caso de múltiplas colisões) 
distance(P, Obj) ->
    PX = maps:get(x, P),
    PY = maps:get(y, P),

    OX = maps:get(x, Obj),
    OY = maps:get(y, Obj),

    math:sqrt(math:pow(PX - OX, 2) + math:pow(PY - OY, 2)).


%funcao de colisão entre um player e um objeto
collides(P, Obj) ->

    PR = radius(maps:get(mass, P)),
    OR = radius(maps:get(mass, Obj)),

    Dist = distance(P, Obj),


    % - objetos venenosos colidem com qualquer sobreposição (Dist <= PR + OR)
    % - objetos comestíveis requerem sobreposição completa (Dist + OR <= PR)

    case maps:get(type, Obj) of
        "poison" -> 
            %para o poison, queremos uma colisão mais permissiva (o jogador pode só tocar para ser afetado)
            Dist =< (PR + OR); %colisão mais permissiva para veneno

        "food" ->
            Dist + OR =< PR; %colisão mais precisa para comida (como o jogador tem que "envolver" o objeto para comer)
            %se quisermos uma colisão mais permissiva para comida, podemos usar:Dist =< (PR + OR) * k, 0 < k < 1
        _ ->
            false
    end.


%encontra o jogador mais próximo que colidiu com o objeto, 
%ou none se não houver colisões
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

%processa todas as colisões entre players e objetos, 
%atualizando o estado dos players e removendo os objetos colididos
handle_collisions(State) ->
    Players = maps:get(players, State),
    Objects = maps:get(objects, State),

    % Reduzimos a lista de objetos, e para cada um, verificamos se algum player o tocou
    {NewPlayers, RemainingObjects} = lists:foldl(fun(Obj, {PAcc, OAcc}) ->
        % Procuramos se existe algum jogador que colidiu com este objeto
        case find_closest_collision(PAcc, Obj) of
            none ->
                {PAcc, [Obj | OAcc]};

            {Socket, P, _Dist} ->
                CurrentMassPlayer = maps:get(mass, P),
                MassObj = maps:get(mass, Obj),

                case maps:get(type, Obj) of
                    "poison" -> 
                        % O jogador perde massa, mas o objeto não é removido (pode ser tocado por outros jogadores)
                        %   max para evitar massa negativa ou muito pequena, pode ser ajustado mais tarde
                        NewMass = max(20.0, CurrentMassPlayer - MassObj),
                        UpdatedPlayer = P#{mass := NewMass},
                        {PAcc#{Socket := UpdatedPlayer}, OAcc};
                    "food"   -> 
                        if 
                            (CurrentMassPlayer > MassObj) -> %consome e o objeto some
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
