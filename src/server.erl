-module(server).
-export([start/1]).

start(Port) ->
    {ok, ListenSocket} = gen_tcp:listen(Port, [binary, {packet, 0}, {active, false}, {reuseaddr, true}]),
    spawn(fun() -> accept_loop(ListenSocket) end).

accept_loop(ListenSocket) ->
    {ok, Socket} = gen_tcp:accept(ListenSocket),
    spawn(fun() -> handle_client(Socket) end),
    accept_loop(ListenSocket).

handle_client(Socket) ->
    case gen_tcp:recv(Socket, 0) of
        {ok, Data} ->
            Request = parse_request(Data, Socket),
            Response = router:route(Request),
            gen_tcp:send(Socket, Response),
            gen_tcp:close(Socket);
        {error, _} ->
            gen_tcp:close(Socket)
    end.

parse_request(Data, Socket) ->
    Lines = binary:split(Data, <<"\r\n">>, [global]),
    [RequestLine | Headers] = Lines,
    [Method, Path, _Version] = binary:split(RequestLine, <<" ">>, [global]),
    {ok, {ClientIP, _Port}} = inet:peername(Socket),
    
    % Parse Headers
    HeaderMap = parse_headers(Headers),
    
    % Grab the real IP from X-Forwarded-For if present
    RealIP = case maps:get(<<"x-forwarded-for">>, HeaderMap, undefined) of
        undefined -> ClientIP;
        ForwardedIP -> 
            % Take the first IP from the list
            [FirstIP | _] = binary:split(ForwardedIP, <<",">>),
            binary_to_list(string:trim(FirstIP))
    end,
    
    #{method => Method, path => Path, ip => RealIP, headers => HeaderMap}.

parse_headers(Headers) ->
    lists:foldl(fun(Line, Acc) ->
        case binary:split(Line, <<": ">>) of
            [Key, Value] -> 
                LowerKey = string:to_lower(binary_to_list(Key)),
                maps:put(list_to_binary(LowerKey), Value, Acc);
            _ -> 
                Acc
        end
    end, #{}, Headers).