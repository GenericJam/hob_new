%{
  configs: [
    %{
      name: "default",
      # ExSlop is a plugin. Listed under checks it is silently ignored.
      plugins: [{ExSlop, []}],
      files: %{included: ["lib/", "test/"], excluded: [~r"/_build/", ~r"/deps/"]},
      strict: true
    }
  ]
}
