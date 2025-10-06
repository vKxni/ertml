-module(ip_handler).
-export([handle/2]).

handle(show_ip, Request) ->
    IP = maps:get(ip, Request),
    IPString = format_ip_safe(IP),
    Data = #{
        ip => list_to_binary(lists:flatten(IPString)),
        message => <<"IP: ">>
    },
    response:json(200, Data).

format_ip_safe(IP) when is_tuple(IP) ->
    format_ip(IP);
format_ip_safe(IP) when is_list(IP) ->
    IP;
format_ip_safe(IP) when is_binary(IP) ->
    binary_to_list(IP);
format_ip_safe(_) ->
    "unknown".

format_ip({A, B, C, D}) ->
    io_lib:format("~p.~p.~p.~p", [A, B, C, D]);
format_ip({A, B, C, D, E, F, G, H}) ->
    io_lib:format("~p:~p:~p:~p:~p:~p:~p:~p", [A, B, C, D, E, F, G, H]).