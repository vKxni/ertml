-module(server).
-export([start/1]).

start(Port) ->
    %% start the rate limiter (per-IP)
    {ok, _Pid} = rate_limiter:start_link(#{rate => 1.0, burst => 5.0}),
    {ok, ListenSocket} =
        gen_tcp:listen(Port, [binary, {packet, 0}, {active, false}, {reuseaddr, true}]),
    spawn(fun() -> accept_loop(ListenSocket) end).

accept_loop(ListenSocket) ->
    {ok, Socket} = gen_tcp:accept(ListenSocket),
    spawn(fun() -> handle_client(Socket) end),
    accept_loop(ListenSocket).

handle_client(Socket) ->
    %% Read until headers end (\r\n\r\n)
    case recv_until_double_crlf(Socket, <<>>, 8192) of
        {ok, Raw} ->
            Request = parse_request(Raw, Socket),
            IPKey = maps:get(ip, Request, <<"unknown">>),
            case rate_limiter:allow_request(IPKey) of
                {ok, _Rem} ->
                    Resp = router:route(Request),
                    gen_tcp:send(Socket, Resp),
                    gen_tcp:close(Socket);
                {error, rate_limited} ->
                    Resp = response:json(429, #{error => <<"Too Many Requests">>}),
                    gen_tcp:send(Socket, Resp),
                    gen_tcp:close(Socket)
            end;
        {error, closed} -> ok;
        {error, _} -> gen_tcp:close(Socket)
    end.

recv_until_double_crlf(_Socket, Acc, Max) when byte_size(Acc) >= Max ->
    {error, too_large};
recv_until_double_crlf(Socket, Acc, Max) ->
    case gen_tcp:recv(Socket, 0) of
        {ok, Data} ->
            New = <<Acc/binary, Data/binary>>,
            case binary:match(New, <<"\r\n\r\n">>) of
                {Pos, _Len} -> {ok, binary:part(New, 0, Pos + 4)};
                nomatch -> recv_until_double_crlf(Socket, New, Max)
            end;
        {error, closed} -> {error, closed};
        {error, Reason} -> {error, Reason}
    end.

parse_request(RawHeaders, Socket) ->
    Lines = binary:split(RawHeaders, <<"\r\n">>, [global]),
    [FirstLineBin | Rest] = Lines,
    FirstLine = binary_to_list(FirstLineBin),
    {MethodStr, RestLine1} = split_first_word(FirstLine),
    {PathStr, _} = split_first_word(RestLine1),
    Method = list_to_binary(MethodStr),
    Path = list_to_binary(PathStr),
    Headers = parse_headers(Rest),
    IP = socket_peer_ip(Socket),
    #{method => Method, path => Path, ip => IP, headers => Headers}.

%% ✅ Fixed to avoid unreachable clause warning
split_first_word(Str) ->
    case string:tokens(Str, " ") of
        [] -> {"", ""};
        [W] -> {W, ""};
        [W|Rest] -> {W, lists:flatten(lists:join(" ", Rest))}
    end.

parse_headers(Lines) ->
    lists:foldl(fun(Line, Acc) ->
        case Line of
            <<>> -> Acc;
            Bin when is_binary(Bin) ->
                case binary:split(Bin, <<": ">>) of
                    [Key, Value] ->
                        LK = string:to_lower(binary_to_list(Key)),
                        maps:put(list_to_binary(LK), Value, Acc);
                    _ -> Acc
                end;
            _ -> Acc
        end
    end, #{}, Lines).

socket_peer_ip(Socket) ->
    case inet:peername(Socket) of
        {ok, {Addr, _Port}} -> ip_to_binary(Addr);
        _ -> <<"unknown">>
    end.

ip_to_binary({A,B,C,D}) ->
    list_to_binary(io_lib:format("~p.~p.~p.~p", [A,B,C,D]));
ip_to_binary({A,B,C,D,E,F,G,H}) ->
    list_to_binary(io_lib:format("~p:~p:~p:~p:~p:~p:~p:~p",
                                 [A,B,C,D,E,F,G,H]));
ip_to_binary(Other) when is_list(Other) -> list_to_binary(Other);
ip_to_binary(Other) when is_binary(Other) -> Other;
ip_to_binary(_) -> <<"unknown">>.
