# a failing step is named, and leaves no process behind

    Code
      cat(film_error(demo))
    Output
      Step 2 of 2 failed: `click("#nothing")`.
      i This is what it looked like: 'test-failed.jpg'.
      Caused by error:
      ! Nothing on the page matches `"#nothing"`.

# what cannot be clicked on fails

    Code
      cat(film_error(click(test_movie(), "under")))
    Output
      Step 1 of 1 failed: `click("under")`.
      i This is what it looked like: 'test-failed.jpg'.
      Caused by error:
      ! `"under"` is covered by `<div#cover>`.
    Code
      cat(film_error(click(test_movie(), "invisible")))
    Output
      Step 1 of 1 failed: `click("invisible")`.
      i This is what it looked like: 'test-failed.jpg'.
      Caused by error:
      ! `"invisible"` is not visible.
    Code
      cat(film_error(click(test_movie(), c(900, 10))))
    Output
      Step 1 of 1 failed: `click(c(900, 10))`.
      i This is what it looked like: 'test-failed.jpg'.
      Caused by error:
      ! `c(900, 10)` is outside of the window, at `c(900, 10)`.

