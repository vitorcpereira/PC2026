-module(lobby_manager).
-export([start/0, loop/4]).


% =========================
% Inicializar ETS do top score
% =========================
start() ->
    ets:new(top_scores, [set, named_table, public]), % top scores -> vazio inicialmente, vai ser persistente entre partidas
    spawn(fun() -> loop([], undefined, get_top_scores_string(), none) end).  % none para GameManager, será passado depois



% =========================
% Loop principal
% =========================
loop(Queue, TimerRef, TopScores, GameManager) ->
    receive

        % Jogador entra na fila de espera
        {join, Pid, Socket, User} ->
            NewQueue = Queue ++ [{Pid, Socket, User}],
            NewSize = length(NewQueue),

            % Enviar status atual da fila e top scores para o cliente
            Msg = io_lib:format("QUEUE_STATUS ~p/4\n", [NewSize]),
            gen_tcp:send(Socket, list_to_binary(Msg)),
            gen_tcp:send(Socket, list_to_binary(TopScores)),

            io:format("~s entrou na fila (~p/4)~n", [User, NewSize]),

            % Verificar se pode começar match (4 jogadores ou timer de 60s com 3 jogadores)
            {FinalQueue, NewTimer} = handle_queue(NewQueue, NewSize, TimerRef, GameManager),
            loop(FinalQueue, NewTimer, TopScores, GameManager);

        
        % Registar o game_manager
        {set_game_manager, GM} ->
            loop(Queue, TimerRef, TopScores, GM);


        % Match terminou -> insere novo score no ranking
        {match_won, User, Kills, Mass} ->

            % Inserir novo score no ETS (com a massa para desempate)
            ets:insert(top_scores, {ets:info(top_scores, size) + 1, User, Kills, Mass}),
            
            % Recalcular top 3 e enviar para todos na fila
            NewTopScores = get_top_scores_string(),
            lists:foreach(fun({_Pid, Socket, _User}) -> gen_tcp:send(Socket, list_to_binary(NewTopScores)) end, Queue),

            loop(Queue, TimerRef, NewTopScores, GameManager);
        

        % Timer expirou com 3 jogadores: formar partida ou aguardar
        timeout ->
            case length(Queue) of
                3 ->
                    % Pedir permissão ao game_manager (verificar limite de partidas)
                    GameManager ! {can_start_match, self()},
                    receive

                        {ok, can_start} ->
                            io:format("Timer expirado, formando partida com 3~n"),
                            form_match(Queue, GameManager),
                            loop([], undefined, TopScores, GameManager); % Fila vazia, timer zerado, à espera de novos jogadores

                        {error, _} ->
                            io:format("Limite de partidas atingido, à espera de mais~n"),
                            loop(Queue, undefined, TopScores, GameManager)
                    end;

                _ ->
                    loop(Queue, undefined, TopScores, GameManager)
            end
    end.



% ========================================
% Lógica para decidir quando iniciar match
% ----------------------------------------
% -> 4 imedianto ou timer com 3
% ========================================
handle_queue(Queue, Size, TimerRef, GameManager) ->
    if
        Size >= 4 ->
            % 4 ou mais: cancelar timer se existir e começar imediatamente
            if TimerRef /= undefined ->
                erlang:cancel_timer(TimerRef);
                true -> ok
            end,

            GameManager ! {can_start_match, self()},
            receive

                {ok, can_start} ->
                    io:format("Fila cheia, formando partida imediatamente~n"),
                    {Match, Rest} = lists:split(4, Queue),
                    form_match(Match, GameManager),
                    {Rest, undefined};

                {error, _} ->
                    io:format("Limite de partidas atingido, à espera de mais~n"),
                    {Queue, TimerRef}
            end;
        

        Size == 3 andalso TimerRef == undefined ->
            % Exatamente 3: iniciar timer de 60s
            io:format("3 na fila, iniciando timer de 60s~n"),
            TRef = erlang:send_after(60000, self(), timeout),
            {Queue, TRef};


        true ->
            % Menos de 3: aguarda mais jogadores
            {Queue, TimerRef}
    end.



% ============================================
% Forma uma partida com 4 jogadores e notifica
% ============================================
form_match(Players, GameManager) ->
    % Notificar game_manager que partida começou
    GameManager ! {match_started, self()},
    receive ok -> ok end,

    % Criar o processo da partida
    MatchPid = match_room:start(Players, GameManager),

    % Notificar cada cliente que entrou na partida
    lists:foreach(fun({Pid, _Socket, _User}) ->
        Pid ! {joined_match, MatchPid}
    end, Players),

    % Avisar os clientes de que a partida foi encontrada
    lists:foreach(fun({_Pid, Socket, _User}) ->
        gen_tcp:send(Socket, <<"MATCH_FOUND\n">>)
    end, Players).



% ============================================
% Gerar string do top 3 scores a partir do ETS
% ============================================
get_top_scores_string() ->
    % Ler todos os scores do ETS
    Scores = ets:tab2list(top_scores),

    % Ordenar por kills DESC, depois por massa DESC (desempate)
    Sorted = lists:sort(fun({_, _, K1, M1}, {_, _, K2, M2}) ->
        if K1 > K2 -> true;
           K1 < K2 -> false;
           true -> M1 > M2  % desempate por massa
        end
    end, Scores),

    Top3 = lists:sublist(Sorted, 3),

    % Formatar cada linha como "Nome(Kills)"
    Formatted = lists:map(fun({_Id, Name, Kills, _Mass}) ->
        io_lib:format("~s(~p)", [Name, Kills])
    end, Top3),
    "TOP_SCORES " ++ string:join(Formatted, " ") ++ "\n".