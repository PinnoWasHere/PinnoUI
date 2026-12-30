local check = require("files_on_disk")

T.test("files on disk: Forever finds every texture and font it asks for", function() check(nil, nil, true) end)
