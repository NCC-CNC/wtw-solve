# source the script's functions
for (f in list.files(test_path("..", "..", "R"), "\\.R$", full.names = TRUE)) {
  source(f)
}
