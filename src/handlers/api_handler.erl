-module(api_handler).
-export([handle/2]).

handle(test1, _Request) ->
    Data = #{
        status => <<"success">>,
        endpoint => <<"test1">>,
        message => <<"Test Endpoint 1">>
    },
    response:json(200, Data);
handle(test2, _Request) ->
    Data = #{
        status => <<"success">>,
        endpoint => <<"test2">>,
        message => <<"Test Endpoint 2">>,
        data => [1, 2, 3, 4, 5]
    },
    response:json(200, Data);
handle(test3, _Request) ->
    Data = #{
        status => <<"success">>,
        endpoint => <<"test3">>,
        message => <<"Test Endpoint 3">>,
        timestamp => erlang:system_time(second)
    },
    response:json(200, Data).
