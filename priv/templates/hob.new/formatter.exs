[
  import_deps: [:ecto, :ecto_sql, :stream_data],
  subdirectories: ["priv/repo/migrations"],
  inputs: ["{mix,hob,.formatter,.credo}.exs", "{config,lib,test}/**/*.{ex,exs}"]
]
