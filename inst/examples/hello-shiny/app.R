library(shiny)
library(ggplot2)

ui <- fluidPage(
  titlePanel("Hello Shiny - Deployment Demo"),

  sidebarLayout(
    sidebarPanel(
      h4("Configuration"),
      sliderInput("bins",
                  "Number of bins:",
                  min = 5,
                  max = 50,
                  value = 30),

      selectInput("color",
                  "Histogram color:",
                  choices = c("steelblue", "darkred", "forestgreen", "purple"),
                  selected = "steelblue"),

      hr(),
      h5("About this demo"),
      p("This app demonstrates shinyconnect deployment."),
      p("Dataset: Old Faithful Geyser waiting times")
    ),

    mainPanel(
      h3("Distribution of Waiting Times"),
      plotOutput("distPlot"),

      hr(),
      h4("Summary Statistics"),
      verbatimTextOutput("summary"),

      hr(),
      p("Deployed using the",
        strong("shinyconnect"),
        "package for SSH-based deployment to Shiny Server.")
    )
  )
)

server <- function(input, output) {

  output$distPlot <- renderPlot({
    x <- faithful$waiting
    bins <- seq(min(x), max(x), length.out = input$bins + 1)

    ggplot(data.frame(waiting = x), aes(x = waiting)) +
      geom_histogram(breaks = bins,
                     fill = input$color,
                     color = "white",
                     alpha = 0.8) +
      labs(
        title = "Distribution of Waiting Times",
        x = "Waiting time to next eruption (mins)",
        y = "Frequency"
      ) +
      theme_minimal(base_size = 14)
  })

  output$summary <- renderPrint({
    summary(faithful$waiting)
  })
}

shinyApp(ui = ui, server = server)
