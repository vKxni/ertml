-module(home_handler).
-export([handle/2]).

handle(index, _Request) ->
    FilePath = filename:join(["src", "priv", "static", "index.html"]),
    % Debug log
    % io:format("Reading HTML from: ~s~n", [FilePath]),
    case file:read_file(FilePath) of
        {ok, HTML} ->
            response:html(200, HTML);
        {error, enoent} ->
            io:format("File not found: ~s~n", [FilePath]),
            response:html(404, <<"<h1>index.html not found</h1>">>);
        {error, Reason} ->
            io:format("Error reading file (~p): ~p~n", [FilePath, Reason]),
            response:html(500, io_lib:format("Error: ~p", [Reason]))
    end.