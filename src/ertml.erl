-module(ertml).
-export([start/0]).

start() ->
    io:format("Running server ...~n"),
    Port = 8080,
    server:start(Port),
    io:format("Server running on http://localhost:~p~n", [Port]),
    receive
        stop -> ok
    end.
