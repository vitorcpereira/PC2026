-module(server).
-export([start/0, accept/2, loop/3, queue_manager/0]).

% =========================
% Função principal do servidor
% =========================

start() ->
    % 1. Processo para contas (Registo/Login/Delete)
    Accounts = auth_manager:start(),
    register(queue_manager, spawn(fun queue_manager/0)),
    % Criar socket TCP na porta 1234
    {ok, Listen} = gen_tcp:listen(1234, [
        binary,            % dados recebidos como binário
        {packet, line},    % ler mensagens linha a linha (terminadas em \n)
        {active, false},   % modo passivo (controlamos recv manualmente)
        {reuseaddr, true}  % reuseaddr -> permite reiniciar servidor rapidamente
    ]),    io:format("Servidor pronto na porta 1234~n"),
    accept(Listen, Accounts).

% =========================
% Aceitar clientes
% =========================
accept(Listen, Accounts) ->
    % Espera por um cliente ligar
    {ok, Socket} = gen_tcp:accept(Listen),
    io:format("Cliente conectado~n"),

    % Passamos o socket e Accounts para o loop
    % Adicionamos 'none' para indicar que o cliente começa sem estar logado
    spawn(fun() -> loop(Socket, Accounts, none) end),
    accept(Listen, Accounts).

% =========================
% Loop do Cliente
% =========================
loop(Socket, AccMan, UserLoggedIn) ->
    case gen_tcp:recv(Socket, 0) of
        {ok, Data} ->
            Command = string:trim(binary_to_list(Data)),
            Words = string:tokens(Command, " "),
            case Words of
                %REGISTER
                ["REGISTER", User, Pass] ->
                    AccMan ! {register, User, Pass, self()},
                    receive
                        ok -> gen_tcp:send(Socket, <<"REGISTER_OK\n">>);
                        {error, _} -> gen_tcp:send(Socket, <<"REGISTER_ERROR\n">>)
                    end,
                    loop(Socket, AccMan, UserLoggedIn);

                %LOGIN
                ["LOGIN", User, Pass] ->
                    AccMan ! {login, User, Pass, self()},
                    receive
                        ok ->
                            gen_tcp:send(Socket, <<"LOGIN_OK\n">>),
                            queue_manager ! {join, self(), Socket, User},
                            loop(Socket, AccMan, User);
                        {error, _} ->
                            gen_tcp:send(Socket, <<"LOGIN_ERROR\n">>),
                            loop(Socket, AccMan, none)
                    end;

                %DELETE
                ["DELETE"] ->
                    if
                        UserLoggedIn == none ->
                            gen_tcp:send(Socket, <<"NEED_LOGIN\n">>);
                        true ->
                            AccMan ! {delete, UserLoggedIn, self()},
                            receive
                                ok -> gen_tcp:send(Socket, <<"DELETE_OK\n">>);
                                {error, _} -> gen_tcp:send(Socket, <<"DELETE_ERROR\n">>)
                            end
                    end,
                    loop(Socket, AccMan, if UserLoggedIn == none -> none; true -> none end);

                _ ->
                    gen_tcp:send(Socket, <<"UNKNOWN\n">>),
                    loop(Socket, AccMan, UserLoggedIn)
            end;
        {error, closed} ->
            ok
    end.


% Gerenciador da fila de espera
queue_manager() ->
    queue_manager([], undefined).

queue_manager(Queue, TimerRef) ->
    receive
        {join, Pid, Socket, User} ->
            NewQueue = Queue ++ [{Pid, Socket, User}],
            NewSize = length(NewQueue),
            gen_tcp:send(Socket, <<"WAITING_QUEUE\n">>),
            io:format("~s entrou na fila (~p/4)~n", [User, NewSize]),

            {FinalQueue, NewTimer} = handle_queue(NewQueue, NewSize, TimerRef),
            queue_manager(FinalQueue, NewTimer);

        timeout ->
            case length(Queue) of
                3 ->
                    io:format("timer expirado, formando partida com 3~n"),
                    form_match(Queue),
                    queue_manager([], undefined);
                _ ->
                    queue_manager(Queue, undefined)
            end
    end.

handle_queue(Queue, Size, TimerRef) ->
    if
        Size >= 4 ->
            if TimerRef /= undefined ->
                erlang:cancel_timer(TimerRef); 
                true -> 
                    ok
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
    %GameRoom = spawn(fun() -> game_room(Players) end)
    lists:foreach(fun({_Pid, Socket, _User}) ->
        gen_tcp:send(Socket, <<"MATCH_FOUND\n">>)
    end, Players).
