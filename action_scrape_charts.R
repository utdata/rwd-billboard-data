# Scrape billboard charts

## Can scrape current charts based on a list of chart slugs.

# Setup
library(tidyverse)
library(rvest)
library(lubridate)
library(here)

# Charts list
chart_sizes <- c("hot-100" = 100L, "billboard-200" = 200L)

# The loop to pull each chart
for (chart in names(chart_sizes)) {
  chart_size <- chart_sizes[[chart]]
  
  # make the url
  scrape_url <- paste(
    "https://www.billboard.com/charts/",
    chart,
    "/",
    sep = ""
  )
  
  # get initial scrape
  scrape_first <- read_html(scrape_url)
  
  # pull date from scrape
  chart_date <- scrape_first |> 
    html_element("div#chart-date-picker") |> 
    html_attr("data-date")
  
  # pull year from scrape
  chart_year <- year(chart_date)
  
  # process results into a tibble
  scrape_tibble <- scrape_first |> 
    html_elements("ul.o-chart-results-list-row") |> 
    html_text2() |> 
    as_tibble()
  
  # process first row
  scrape_toprow <- scrape_tibble |>
    slice(1) |> 
    mutate(
      data_cleaned = str_remove_all(value, " NEW\nNEW|LW\n|PEAK\n|WEEKS ON CHART\n|WEEKS AT NO. 1\n|WEEKS\n"),
      data_cleaned = str_remove_all(data_cleaned, " RE- ENTRY\n|RE- ENTRY|RE-ENTRY"),
      data_cleaned = str_extract(data_cleaned, "^((?:[^\n]*\n){6}[^\n]*)") # sevens
    ) |> 
    select(data_cleaned, value) |>
    separate(
      col = data_cleaned,
      sep = "\n",
      into = c(
        "current_week",
        "title",
        "performer",
        "last_week",
        "peak_pos",
        "wks_at_no1",
        "wks_on_chart"
      )
    ) |>
    select(-value) |>
    mutate(chart_week = chart_date, .before = current_week)
  
  # process rest of rows
  scrape_rest <- scrape_tibble |>
    slice(2:chart_size) |>
    mutate(
      data_cleaned = str_remove_all(value, "WEEKS AT NO\\. 1\n[0-9-]+\n"),
      data_cleaned = str_remove_all(data_cleaned, " NEW\nNEW|LW\n|PEAK\n|WEEKS ON CHART\n|WEEKS\n"),
      data_cleaned = str_remove_all(data_cleaned, " RE- ENTRY\n|RE- ENTRY|RE-ENTRY"),
      data_cleaned = str_extract(data_cleaned, "^((?:[^\n]*\n){5}[^\n]*)") # sevens
    ) |> 
    select(data_cleaned, value) |>
    separate(
      col = data_cleaned,
      sep = "\n",
      into = c(
        "current_week",
        "title",
        "performer",
        "last_week",
        "peak_pos",
        # "wks_at_no1",
        "wks_on_chart"
      )
    ) |>
    select(-value) |>
    mutate(chart_week = chart_date, .before = current_week)
  
  # bind them
  scrape_clean <- scrape_toprow |> 
    bind_rows(scrape_rest)

  if (!identical(scrape_clean$current_week, as.character(seq_len(chart_size)))) {
    stop(sprintf("Incomplete %s chart for %s: expected ranks 1 to %d", chart, chart_date, chart_size))
  }
  
  # name path to save file
  folder_path <- paste("data-scraped/", chart, "/", chart_year, "/", sep = "")
  
  # create the directory if it doesn't exist
  if (!dir.exists(here(folder_path))) {dir.create(here(folder_path), recursive = TRUE)}
  
  # write the file
  scrape_clean |> write_csv(paste(folder_path, chart_date, ".csv", sep = ""))
  
}
