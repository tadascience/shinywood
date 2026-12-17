# Films the app of this folder.
library(shinywood)

movie(system.file("example", package = "shinywood"), "watchlist.mp4") |>
  say("A list of films to watch", seconds = 2) |>
  click("title") |>
  type("Playtime") |>
  say("Drag to choose the year") |>
  drag("year", by = c(11, 0)) |>
  click("add") |>
  say("The film is in the list, and in the plot") |>
  pause(2) |>
  expect_text("films", "Playtime") |>
  film()
