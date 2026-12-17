# Films one of the example apps of shiny.
library(shinywood)

app <- system.file("examples-shiny", "03_reactivity", package = "shiny")

movie(app, "reactivity.mp4") |>
  say("The page follows what you choose", seconds = 2) |>
  click("dataset") |>
  click("[data-value=cars]") |>
  pause(1) |>
  say("And what you type") |>
  click("caption") |>
  zoom_in("caption", zoom = 1.8) |>
  type("Speed and stopping distance", replace = TRUE) |>
  pause(1.5) |>
  zoom_out() |>
  pause(1) |>
  expect_text("h3", "Speed and stopping distance") |>
  expect_text("summary", "dist") |>
  film()
