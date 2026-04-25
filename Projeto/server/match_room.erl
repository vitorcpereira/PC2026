-module(match_room).
-export([start/2, init/2]).

-define(TICK, 33).  % ~30 FPS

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
    #{players => PlayerMap}.


create_players([], _Index, Acc) ->
    Acc;

create_players([{_Pid, Socket, User} | Rest], Index, Acc) ->

    Player = #{
        user => User,
        x => 100.0 + (150.0 * Index),
        y => 200.0,
        angle => 0.0,
        mass => 100.0
    },

    create_players(Rest, Index + 1, Acc#{Socket => Player}).


% =========================
% LOOP PRINCIPAL
% =========================
loop(State, GameManager) ->
    receive

        % =====================
        % TICK DO JOGO
        % =====================
        tick ->

            send_state(State),

            erlang:send_after(?TICK, self(), tick),

            loop(State, GameManager);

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


% =========================
% ENVIAR ESTADO
% =========================
send_state(State) ->
    PlayersMap = maps:get(players, State),

    Msg = build_state_message(PlayersMap),

    maps:foreach(fun(Socket, _Player) ->
        gen_tcp:send(Socket, Msg)
    end, PlayersMap).


% =========================
% CONSTRUIR MENSAGEM
% =========================
build_state_message(PlayersMap) ->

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

    ObjectLines = [],  % ainda não há objetos no Passo 2
    End = "END_STATE\n",

    iolist_to_binary([Header, lists:reverse(PlayerLines), ObjectLines, End]).
    
    