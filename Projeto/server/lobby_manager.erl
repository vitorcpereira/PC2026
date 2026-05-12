-module(lobby_manager).
-export([start/0, loop/4]).

start() ->
    % Inicializar ETS para top scores (vazio inicialmente, será preenchido dinamicamente)
    ets:new(top_scores, [set, named_table, public]),
    spawn(fun() -> loop([], undefined, get_top_scores_string(), none) end).  % none para GameManager, será passado depois


loop(Queue, TimerRef, TopScores, GameManager) ->
    receive

        {join, Pid, Socket, User} ->
            NewQueue = Queue ++ [{Pid, Socket, User}],
            NewSize = length(NewQueue),

            % Enviar status da fila e top scores para o cliente
            %gen_tcp:send(Socket, <<"WAITING_QUEUE\n">>),
            Msg = io_lib:format("QUEUE_STATUS ~p/4\n", [NewSize]),
            gen_tcp:send(Socket, list_to_binary(Msg)),
            gen_tcp:send(Socket, list_to_binary(TopScores)),

            io:format("~s entrou na fila (~p/4)~n", [User, NewSize]),

            {FinalQueue, NewTimer} = handle_queue(NewQueue, NewSize, TimerRef, GameManager),
            loop(FinalQueue, NewTimer, TopScores, GameManager);

        {update_score, User, Score} ->
            % Atualizar scores quando partida termina (por agora, só loga)
            io:format("Atualizar score de ~s para ~p~n", [User, Score]),
            
            NewTopScores = get_top_scores_string(),  % Recalcular
            loop(Queue, TimerRef, NewTopScores, GameManager);

        {set_game_manager, GM} ->
            loop(Queue, TimerRef, TopScores, GM);

        {match_won, User, Score} ->
            % Inserir novo score no ETS (posição temporária, será reordenada)
            ets:insert(top_scores, {ets:info(top_scores, size) + 1, User, Score}),

            % Reordenar top 3: apagar tudo, reinsirir ordenado
            AllScores = ets:tab2list(top_scores),
            Sorted = lists:sort(fun({_, _, S1}, {_, _, S2}) -> S1 >= S2 end, AllScores),
            ets:delete_all_objects(top_scores),
            lists:foreach(fun({Pos, U, S}) -> ets:insert(top_scores, {Pos, U, S}) end, lists:sublist(Sorted, 3)),
            
            % Broadcast TOP_SCORES para todos na fila
            NewTopScores = get_top_scores_string(),
            lists:foreach(fun({_Pid, Socket, _User}) -> gen_tcp:send(Socket, list_to_binary(NewTopScores)) end, Queue),
            loop(Queue, TimerRef, NewTopScores, GameManager);
        
        timeout ->
            case length(Queue) of
                3 ->
                    GameManager ! {can_start_match, self()},
                    receive
                        {ok, can_start} ->
                            io:format("Timer expirado, formando partida com 3~n"),
                            form_match(Queue, GameManager),
                            loop([], undefined, TopScores, GameManager);
                        {error, _} ->
                            io:format("Limite de partidas atingido, à espera de mais~n"),
                            loop(Queue, undefined, TopScores, GameManager)
                    end;
                _ ->
                    loop(Queue, undefined, TopScores, GameManager)
            end
    end.

handle_queue(Queue, Size, TimerRef, GameManager) ->
    if
        Size >= 4 ->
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
            io:format("3 na fila, iniciando timer de 60s~n"),
            TRef = erlang:send_after(60000, self(), timeout),
            {Queue, TRef};

        true ->
            {Queue, TimerRef}
    end.


form_match(Players, GameManager) ->
    % Notificar game_manager que partida começou
    GameManager ! {match_started, self()},
    receive ok -> ok end,

    % Criar o processo da partida
    MatchPid = match_room:start(Players, GameManager),

    lists:foreach(fun({Pid, _Socket, _User}) ->
        Pid ! {joined_match, MatchPid}
    end, Players),

    % Avisar os clientes de que a partida foi encontrada
    lists:foreach(fun({_Pid, Socket, _User}) ->
        gen_tcp:send(Socket, <<"MATCH_FOUND\n">>)
    end, Players).


get_top_scores_string() ->
    % Ler do ETS e formatar string
    Scores = ets:tab2list(top_scores),
    Sorted = lists:sort(fun({_, _, S1}, {_, _, S2}) -> S1 >= S2 end, Scores),
    Top3 = lists:sublist(Sorted, 3),
    Formatted = lists:map(fun({Pos, Name, Score}) ->
        io_lib:format("~p. ~s(~p)", [Pos, Name, Score])
    end, Top3),
    "TOP_SCORES " ++ string:join(Formatted, " ") ++ "\n".