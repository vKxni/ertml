-module(router).
-export([route/1]).

%% Routes
routes() ->
    [
        {<<"/">>, home_handler, index},
        {<<"/api/test1">>, api_handler, test1},
        {<<"/api/test2">>, api_handler, test2},
        {<<"/api/test3">>, api_handler, test3},
        {<<"/ip">>, ip_handler, show_ip}
    ].

route(Request) ->
    Path = maps:get(path, Request),
    case find_handler(Path) of
        {ok, Handler, Action} ->
            Handler:handle(Action, Request);
        not_found ->
            response:not_found()
    end.

find_handler(Path) ->
    case lists:keyfind(Path, 1, routes()) of
        {Path, Handler, Action} -> {ok, Handler, Action};
        false -> not_found
    end.