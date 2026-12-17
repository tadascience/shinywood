# A list of films to watch, to show what shinywood does. See demo.R.
library(shiny)
library(bslib)

ui <- page_sidebar(
  title = "Watchlist",
  sidebar = sidebar(
    textInput("title", "Film"),
    sliderInput("year", "Year", 1900, 2025, 1960, sep = ""),
    actionButton("add", "Add", class = "btn-primary")
  ),
  layout_columns(
    card(card_header("Films"), tableOutput("films")),
    card(card_header("By decade"), plotOutput("decades"))
  )
)

server <- function(input, output, session) {
  films <- reactiveVal(data.frame(
    Title = c("Metropolis", "Vertigo", "Cléo from 5 to 7", "Alien"),
    Year = c(1927L, 1958L, 1962L, 1979L)
  ))

  observeEvent(input$add, {
    req(input$title)
    films(rbind(films(), data.frame(Title = input$title, Year = input$year)))
    updateTextInput(session, "title", value = "")
  })

  output$films <- renderTable(films()[order(films()$Year), ], width = "100%")

  output$decades <- renderPlot({
    decades <- factor(
      films()$Year %/% 10 * 10,
      levels = seq(1900, 2020, by = 10)
    )
    barplot(table(decades), col = "#0d6efd", border = NA, las = 1, yaxt = "n")
  })
}

shinyApp(ui, server)
