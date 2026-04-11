-module(auth_manager).
-export([start/0, loop/1]).

% =========================
% Iniciar gestor contas
% =========================
start() ->
    spawn(fun() -> loop(#{} ) end).


% =========================
% Loop principal
% =========================
loop(Users) ->
    receive

        % =========================
        % REGISTER
        % =========================
        {register, User, Pass, From} ->
            io:format("A tentar registar utilizador: ~p~n", [User]),
            case maps:is_key(User, Users) of

                % caso ache um user, dá erro a dizer que já existe
                true ->
                    io:format("Erro! User já existe.~n"),
                    From ! {error, exists},
                    loop(Users);
                
                % caso contrário, cria um novo user
                false ->
                    io:format("Sucesso! Novo utilizador guardado.~n"),
                    NewUsers = maps:put(User, Pass, Users),
                    From ! ok,
                    loop(NewUsers)
            end;


        % =========================
        % LOGIN
        % =========================
        {login, User, Pass, From} ->
            io:format("A tentar fazer login no utilizador: ~p~n", [User]),
            case maps:find(User, Users) of

                % se não achar tal user, dá erro
                error ->
                    io:format("Erro! Não existe esse user~n"),
                    From ! {error, no_user},
                    loop(Users);

                % se achar o user, vai verificar se a pass coincide
                {ok, StoredPass} ->
                    case StoredPass == Pass of

                        % se coincidir, tudo ok
                        true ->
                            io:format("Sucesso! Login feito.~n"),
                            From ! ok;

                        % se não coincidir, dá erro
                        false ->
                            io:format("Erro! Password não coincide.~n"),
                            From ! {error, wrong_pass}
                    end,
                    loop(Users)
            end;


        % =========================
        % DELETE
        % =========================
        {delete, User, From} ->
            io:format("A tentar eliminar utilizador: ~p~n", [User]),
            case maps:is_key(User, Users) of
                
                % se o user existir, vai apagá-lo
                true ->
                    io:format("Sucesso! Utilizador excluído.~n"),
                    NewUsers = maps:remove(User, Users),
                    From ! ok,
                    loop(NewUsers);

                % se não existir, dá erro
                false ->
                    io:format("Erro! Não existe esse user.~n"),
                    From ! {error, no_user},
                    loop(Users)
            end
    end.