test_that("a movie lists its steps", {
  demo <- movie("app", "demo.mp4") |>
    say("Hello") |>
    click("#history") |>
    double_click(c(400, 300.25)) |>
    move(at_js("node(label)", label = "A")) |>
    drag("size", by = c(10, 0)) |>
    type("Loss of a partner") |>
    press("Shift+Tab") |>
    pause(2) |>
    expect_text("said", "Hello")
  expect_snapshot(demo)
  expect_snapshot(movie("app", "demo.mp4"))
})

test_that("steps show values, also from a loop", {
  demo <- movie("app", "demo.mp4")
  for (id in c("a", "b")) {
    demo <- click(demo, id)
  }
  labels <- vapply(demo$steps, \(step) step$label, "")
  expect_equal(labels, c('click("a")', 'click("b")'))
})

test_that("arguments are checked", {
  demo <- movie("app", "demo.mp4")
  expect_snapshot(error = TRUE, {
    movie(1, "demo.mp4")
    movie("app", "demo.gif")
    movie("app", "demo.mp4", fps = 0)
    click("#history")
    click(demo, 1)
    drag(demo, "a")
    press(demo, "Return")
    zoom_in(demo, "a", zoom = 0.5)
    say(demo, 1)
    at_js("f(x)", 1)
    film(demo)
  })
})

test_that("keys have what Chrome needs", {
  expect_equal(parse_key("Enter")$text, "\r")
  expect_equal(parse_key("Shift+Tab")$modifiers, 8)
  expect_equal(parse_key("+")$text, "+")
  expect_equal(parse_key("a")$windowsVirtualKeyCode, 65)
  # Has the code of an arrow in ASCII.
  expect_null(parse_key("'")$windowsVirtualKeyCode)
  expect_null(parse_key("Ctrl+a")$text)
})

test_that("values get to JavaScript as they are", {
  expect_equal(
    js_call("f", "it's \"me\"", 1, NULL),
    "f(\"it's \\\"me\\\"\", 1, null)"
  )
  expect_match(
    js_function("f(x); ", list(x = "a")),
    "((x) => {\nreturn (f(x)\n);\n})(\"a\")",
    fixed = TRUE
  )
})

test_that("the objects that an app uses are found", {
  withr::defer(rm(sw_helper, sw_data, sw_unused, envir = globalenv()))
  assign("sw_data", 1:3, globalenv())
  assign("sw_unused", 1, globalenv())
  helper <- function() sum(sw_data)
  environment(helper) <- globalenv()
  assign("sw_helper", helper, globalenv())
  server <- function(input, output) output$x <- shiny::renderText(sw_helper())
  environment(server) <- globalenv()

  app <- shiny::shinyApp(shiny::fluidPage(), server)
  expect_setequal(names(global_objects(app)), c("sw_helper", "sw_data"))
})

test_that("views stay in the window, and follow the pointer", {
  stage <- list(size = c(800, 600), view = full_view)
  expect_equal(
    view_around(stage, c(400, 300), 2),
    list(x = 200, y = 150, zoom = 2)
  )
  expect_equal(
    view_around(stage, c(10, 590), 2),
    list(x = 0, y = 300, zoom = 2)
  )

  # Without zoom, there is nothing to follow.
  expect_equal(view_showing(stage, c(799, 1)), full_view)
  stage$view <- view_around(stage, c(400, 300), 2)
  expect_equal(view_showing(stage, c(400, 300)), stage$view)
  expect_equal(
    view_showing(stage, c(799, 300)),
    list(x = 400, y = 150, zoom = 2)
  )

  # What is in the corner of both views stays there.
  between <- view_between(full_view, list(x = 400, y = 300, zoom = 2), 0.5)
  expect_equal(between$x + 800 / between$zoom, 800)
  expect_equal(view_between(full_view, stage$view, 1), stage$view)
})

test_that("zooming in fits the element, within limits", {
  stage <- list(size = c(800, 600))
  expect_equal(zoom_to_fit(stage, NULL), 2)
  expect_equal(zoom_to_fit(stage, c(100, 20)), 2)
  expect_equal(zoom_to_fit(stage, c(400, 20)), 1.6)
  expect_equal(zoom_to_fit(stage, c(100, 400)), 1.2)
  expect_equal(zoom_to_fit(stage, c(800, 2000)), 1)
})

test_that("Chrome does not copy itself on macOS, and keeps the other arguments", {
  expect_equal(chrome_args("--mute-audio", macos = FALSE), "--mute-audio")
  expect_equal(
    chrome_args(c("--disable-features=A,B", "--mute-audio"), macos = TRUE),
    c("--mute-audio", "--disable-features=A,B,MacAppCodeSignClone")
  )
  expect_equal(
    chrome_args(NULL, macos = TRUE),
    "--disable-features=MacAppCodeSignClone"
  )
})
