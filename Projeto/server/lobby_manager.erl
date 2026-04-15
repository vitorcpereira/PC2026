-module(lobby_manager).
-export([start/0, loop/2]).

start() ->
    spawn(fun() -> loop([], undefined) end).

loop(Queue, TimerRef) ->
    receive

        {join, Pid, Socket, User} ->
            NewQueue = Queue ++ [{Pid, Socket, User}],
            NewSize = length(NewQueue),

            %gen_tcp:send(Socket, <<"WAITING_QUEUE\n">>),
            Msg = io_lib:format("QUEUE_STATUS ~p/4\n", [NewSize]),
            gen_tcp:send(Socket, list_to_binary(Msg)),
            io:format("~s entrou na fila (~p/4)~n", [User, NewSize]),

            {FinalQueue, NewTimer} = handle_queue(NewQueue, NewSize, TimerRef),
            loop(FinalQueue, NewTimer);

        timeout ->
            case length(Queue) of
                3 ->
                    io:format("timer expirado, formando partida com 3~n"),
                    form_match(Queue),
                    loop([], undefined);
                _ ->
                    loop(Queue, undefined)
            end
    end.

handle_queue(Queue, Size, TimerRef) ->
    if
        Size >= 4 ->
            if TimerRef /= undefined ->
                erlang:cancel_timer(TimerRef);
                true -> ok
            end,
            io:format("fila cheia, formando partida imediatamente~n"),
            {Match, Rest} = lists:split(4, Queue),
            form_match(Match),
            {Rest, undefined};

        Size == 3 andalso TimerRef == undefined ->
            io:format("3 na fila, iniciando timer de 60s~n"),
            TRef = erlang:send_after(60000, self(), timeout),
            {Queue, TRef};

        true ->
            {Queue, TimerRef}
    end.

form_match(Players) ->
    lists:foreach(fun({_Pid, Socket, _User}) ->
        gen_tcp:send(Socket, <<"MATCH_FOUND\n">>)
    end, Players).