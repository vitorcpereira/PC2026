-module(server).
-export([start/0, accept/2, loop/4]).


% ============================
% Inicializar o servidor
% ============================
start() ->
    % Iniciar processos principais:
    Accounts = auth_manager:start(),    % Gerir login/register/delete
    GameManager = game_manager:start(), % Controlar limite de partidas
    Lobby = lobby_manager:start(),      % Fila de espera e ranking top scores


    % Passar GameManager para lobby
    Lobby ! {set_game_manager, GameManager},
    register(lobby_manager, Lobby),    


    % Criar socket TCP na porta 1234
    {ok, Listen} = gen_tcp:listen(1234, [
        binary,            % dados recebidos como binário
        {packet, line},    % ler mensagens linha a linha (terminadas em \n)
        {active, false},   % modo passivo (controlamos recv manualmente)
        {reuseaddr, true}  % reuseaddr -> permite reiniciar servidor rapidamente
    ]),
    
    io:format("Servidor pronto na porta 1234~n"),
    accept(Listen, Accounts).



% =========================
% Aceitar clientes
% =========================
accept(Listen, Accounts) ->
    % Bloqueia até um cliente se ligar
    {ok, Socket} = gen_tcp:accept(Listen),
    io:format("Cliente conectado~n"),

    % Passamos o socket e Accounts para o loop
    % 'none' para indicar que o cliente começa sem estar logado
    spawn(fun() -> loop(Socket, Accounts, none, none) end),
    accept(Listen, Accounts).



% =========================
% Loop do Cliente
% =========================
loop(Socket, AccMan, UserLoggedIn, MatchPid) ->

    % Verificar se há mensagens de macth pendentes
    receive
        {joined_match, NewMatchPid} ->
            io:format("Recebeu MatchPid: ~p~n", [NewMatchPid]),
            loop(Socket, AccMan, UserLoggedIn, NewMatchPid)
    after 0 ->
        ok
    end,


    % Ler a próxima mensgaem do cliente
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
                    loop(Socket, AccMan, UserLoggedIn,none);


                %LOGIN
                ["LOGIN", User, Pass] ->
                    AccMan ! {login, User, Pass, self()},
                    receive
                        ok ->
                            gen_tcp:send(Socket, <<"LOGIN_OK\n">>),
                            loop(Socket, AccMan, User, none);
                        {error, _} ->
                            gen_tcp:send(Socket, <<"LOGIN_ERROR\n">>),
                            loop(Socket, AccMan, none, none)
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
                    loop(Socket, AccMan, none, none);

                
                % Entrar na fila de espera por match
                ["JOIN_QUEUE"] ->
                    if
                        UserLoggedIn == none ->
                            gen_tcp:send(Socket, <<"NEED_LOGIN\n">>),
                            loop(Socket, AccMan, UserLoggedIn, MatchPid);
                        true ->
                            % Notificar lobby que o user entrou na fila
                            lobby_manager ! {join, self(), Socket, UserLoggedIn}, 
                            gen_tcp:send(Socket, <<"JOINED_QUEUE\n">>)

                    end,                         
                    loop(Socket, AccMan, UserLoggedIn, MatchPid);


                % Input do jogo: LEFT, RIGHT, UP
                ["INPUT", _User, CommandDir] ->
                    % Enviar para o match (processo do jogo)
                    case MatchPid of
                        none ->
                            gen_tcp:send(Socket, <<"NO_MATCH\n">>);
                        _ ->
                            MatchPid ! {input, Socket, CommandDir}
                    end,
                    loop(Socket, AccMan, UserLoggedIn, MatchPid);


                _ ->
                    gen_tcp:send(Socket, <<"UNKNOWN\n">>),
                    loop(Socket, AccMan, UserLoggedIn, MatchPid)
            end;

        % Cliente desligou
        {error, closed} ->
            ok
end.