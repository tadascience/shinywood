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
