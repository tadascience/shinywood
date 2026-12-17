# a movie lists its steps

    Code
      demo
    Output
      <movie> demo.mp4, 1920 x 1080, 20 images per second
      1. say("Hello")
      2. click("#history")
      3. double_click(c(400, 300.2))
      4. move(at_js("node(label)", label = "A"))
      5. drag("size", by = c(10, 0))
      6. type("Loss of a partner")
      7. press("Shift+Tab")
      8. pause(2)
      9. expect_text("said", "Hello")

---

    Code
      movie("app", "demo.mp4")
    Output
      <movie> demo.mp4, 1920 x 1080, 20 images per second
      No steps yet.

# arguments are checked

    Code
      movie(1, "demo.mp4")
    Condition
      Error in `movie()`:
      ! `app` must be a folder, a URL, an app object, or a function that returns one.
    Code
      movie("app", "demo.gif")
    Condition
      Error in `movie()`:
      ! `path` must end with ".mp4", not "demo.gif".
    Code
      movie("app", "demo.mp4", fps = 0)
    Condition
      Error in `movie()`:
      ! `fps` must be a number, more than 0.
    Code
      click("#history")
    Condition
      Error in `click()`:
      ! `movie` must be a movie.
      i Start with `movie()`, and add steps to it with a pipe.
    Code
      click(demo, 1)
    Condition
      Error in `click()`:
      ! `at` is not a target.
      i Use an id, a CSS selector, coordinates such as `c(400, 300)`, or `at_js()`.
    Code
      drag(demo, "a")
    Condition
      Error in `drag()`:
      ! Use either `to` or `by`.
    Code
      press(demo, "Return")
    Condition
      Error in `press()`:
      ! "Return" is not a key.
      i Use a character or one of "Enter", "Tab", "Escape", "Backspace", "Delete", "Space", "ArrowUp", "ArrowDown", "ArrowLeft", "ArrowRight", "Home", "End", "PageUp", and "PageDown", after "Alt+", "Ctrl+", "Meta+", or "Shift+" if needed.
    Code
      zoom_in(demo, "a", zoom = 0.5)
    Condition
      Error in `zoom_in()`:
      ! `zoom` must be 1 or more.
    Code
      say(demo, 1)
    Condition
      Error in `say()`:
      ! `text` must be a string, and not empty.
    Code
      at_js("f(x)", 1)
    Condition
      Error in `at_js()`:
      ! Values for JavaScript must have names.
    Code
      film(demo)
    Condition
      Error in `film()`:
      ! There is nothing to film: the movie has no steps.

