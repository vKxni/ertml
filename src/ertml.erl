-module(ertml).
-export([start/0]).
-include_lib("kernel/include/logger.hrl").

start() ->
    logger:notice("Running server ..."),
    Port = 8080,
    server:start(Port),
    logger:notice("Server running on http://localhost:~p", [Port]),
    receive
        stop -> ok
    end.
