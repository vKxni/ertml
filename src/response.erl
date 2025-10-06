-module(response).
-export([json/2, not_found/0, text/2, html/2]).

json(StatusCode, Data) ->
    Body = encode_json(Data),
    build_response(StatusCode, "application/json", Body).

text(StatusCode, Text) ->
    build_response(StatusCode, "text/plain", list_to_binary(Text)).

html(StatusCode, HTML) ->
    build_response(StatusCode, "text/html; charset=utf-8", HTML).

not_found() ->
    text(404, "404 - Not Found").

build_response(StatusCode, ContentType, Body) ->
    StatusText = status_text(StatusCode),
    BodyBin = iolist_to_binary(Body),
    iolist_to_binary([
        <<"HTTP/1.1 ">>, integer_to_binary(StatusCode), <<" ">>, StatusText, <<"\r\n">>,
        <<"Content-Type: ">>, list_to_binary(ContentType), <<"\r\n">>,
        <<"Content-Length: ">>, integer_to_binary(byte_size(BodyBin)), <<"\r\n">>,
        <<"\r\n">>,
        BodyBin
    ]).

status_text(200) -> <<"OK">>;
status_text(404) -> <<"Not Found">>;
status_text(_) -> <<"Unknown">>.

%% Easy JSON encoding for maps and lists
encode_json(Map) when is_map(Map) ->
    Pairs = maps:fold(fun(K, V, Acc) -> [encode_pair(K, V) | Acc] end, [], Map),
    iolist_to_binary([<<"{">>, lists:join(<<",">>, lists:reverse(Pairs)), <<"}">>]);
encode_json(List) when is_list(List) ->
    Items = [encode_value(Item) || Item <- List],
    iolist_to_binary([<<"[">>, lists:join(<<",">>, Items), <<"]">>]).

encode_pair(Key, Value) ->
    [<<"\"">>, atom_or_binary(Key), <<"\":">>, encode_value(Value)].

encode_value(V) when is_binary(V) -> [<<"\"">>, V, <<"\"">>];
encode_value(V) when is_atom(V) -> [<<"\"">>, atom_to_binary(V, utf8), <<"\"">>];
encode_value(V) when is_integer(V) -> integer_to_binary(V);
encode_value(V) when is_list(V) -> encode_json(V);
encode_value(V) when is_map(V) -> encode_json(V).

atom_or_binary(A) when is_atom(A) -> atom_to_binary(A, utf8);
atom_or_binary(B) when is_binary(B) -> B.