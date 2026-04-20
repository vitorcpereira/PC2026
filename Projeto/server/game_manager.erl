-module(game_manager).
-export([start/0, loop/1]).

% =========================
% Iniciar gestor de partidas
% =========================
start() ->
    spawn(fun() -> loop(0) end).  % Começa com 0 partidas ativas

% =========================
% Loop principal
% =========================
loop(ActiveMatches) ->
    receive
        % O Lobby pergunta se pode começar um jogo
        {can_start_match, From} ->
            if ActiveMatches < 4 ->
                From ! {ok, can_start},
                loop(ActiveMatches);
            true ->
                From ! {error, max_matches_reached},
                loop(ActiveMatches)
            end;

        % Adiciona uma nova partida
        {match_started, From} ->
            NewActive = ActiveMatches + 1,
            io:format("Partida iniciada. Partidas ativas: ~p~n", [NewActive]),
            From ! ok,
            loop(NewActive);

        % Quando uma partida (fazer na tarefa 3) terminar, vai avisar aqui
        {match_ended, From} ->
            NewActive = max(0, ActiveMatches - 1),
            io:format("Partida terminada. Partidas ativas: ~p~n", [NewActive]),
            From ! ok,
            loop(NewActive)
    end.
