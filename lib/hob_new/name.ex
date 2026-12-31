defmodule HobNew.Name do
  @moduledoc """
  The name of a new app, in the three forms a generated project uses.

      iex> HobNew.Name.parse("my_notes")
      {:ok, %HobNew.Name{app: "my_notes", module: "MyNotes", title: "My Notes"}}

  A name ends up as an OTP application, an Elixir module, a folder and several
  file names, on Windows as well as macOS and Linux, so `parse/1` accepts only
  what works as all of them. `app` stays a string: input never becomes an atom.
  """

  @enforce_keys [:app, :module, :title]
  defstruct [:app, :module, :title]

  @type t :: %__MODULE__{app: String.t(), module: String.t(), title: String.t()}

  # Leaves room for the rest of the path: Windows tools still stop at 260
  # characters, and the name appears more than once in a build path.
  @max_length 64

  @elixir_words ~w(after and catch do else end false fn in nil not or rescue true when)

  @erlang_words ~w(after and andalso band begin bnot bor bsl bsr bxor case catch cond div else
                   end fun if let maybe not of or orelse receive rem try when xor)

  @reserved_words Enum.uniq(@elixir_words ++ @erlang_words)

  # Windows keeps these for devices, with or without a file extension.
  @windows_devices ~w(con prn aux nul) ++
                     for(port <- ~w(com lpt), digit <- 0..9, do: "#{port}#{digit}")

  # Mix refuses these for `mix new` too. Erlang turns its own command-line flags
  # into application settings, so a release of an app called boot_var can't start.
  @mix_names ~w(boot_var compile config configfd env otp pa path pz run s setcookie test)

  # erl_docgen, toolbar and typer come from older Erlang versions.
  @erlang_apps ~w(asn1 common_test compiler crypto debugger dialyzer diameter edoc eldap erl_docgen
                  erl_interface erts et eunit ftp inets jinterface kernel megaco mnesia observer
                  odbc os_mon parsetools public_key reltool runtime_tools sasl snmp ssh ssl stdlib
                  syntax_tools tftp toolbar tools typer wx xmerl)

  @elixir_apps ~w(eex elixir ex_unit hex iex logger mix)

  @hob_apps ~w(hob hob_components hob_dev hob_native hob_new)

  # Everything the generated mix.exs brings in, hob's own dependencies included. The
  # generated project's test notices one that is missing.
  @dependency_apps ~w(bandit bunt cc_precompiler credo db_connection decimal ecto ecto_sql
                      ecto_sqlite3 elixir_make ex_slop exqlite file_system hpax jason mime
                      phoenix phoenix_html phoenix_live_view phoenix_pubsub phoenix_template plug
                      plug_crypto rustler rustler_precompiled safe_rpc stream_data telemetry
                      thousand_island websock websock_adapter)

  @apps @erlang_apps ++ @elixir_apps ++ @hob_apps ++ @dependency_apps

  # Read while compiling, so the lists match the Elixir and Erlang that build
  # the archive.
  @loaded_modules [:kernel, :stdlib, :elixir]
                  |> Enum.flat_map(&Application.spec(&1, :modules))
                  |> Enum.concat(:erlang.pre_loaded())
                  |> Enum.map(&Atom.to_string/1)

  @erlang_modules Enum.reject(@loaded_modules, &String.starts_with?(&1, "Elixir."))

  # Lower case, because macOS and Windows would treat Uri.beam and URI.beam as
  # the same file.
  @elixir_modules (for "Elixir." <> module <- @loaded_modules, uniq: true do
                     module |> String.split(".") |> hd() |> String.downcase()
                   end)

  @app_modules Enum.map(@apps, &String.replace(&1, "_", ""))

  # Defined by stream_data, whose application name doesn't give it away, and the names
  # the generated project gives to Ecto.Adapters.SQL and Hob.Application.Identity.
  @dependency_modules ~w(exunitproperties identity sql)

  @taken_modules Enum.uniq(@elixir_modules ++ @app_modules ++ @dependency_modules)

  @doc """
  Checks `name` and works out its module name and window title.

  A name starts with a lowercase ASCII letter, continues with lowercase letters,
  digits and underscores, and is at most #{@max_length} characters long. It can't
  be:

    * a word Elixir or Erlang reserves, or a name Mix refuses;
    * a device name on Windows;
    * an application that comes with Elixir or Erlang, one of hob's, or one of the
      packages a generated app uses, such as Ecto and Credo;
    * a module from Elixir or those packages, or from Erlang's `kernel` and
      `stdlib`.

  The error is a sentence to show to the person who typed the name.

      iex> HobNew.Name.parse("string")
      {:error, ~s("string" would create the module String, which is already taken; choose another name, such as my_string)}
  """
  @spec parse(String.t()) :: {:ok, t()} | {:error, String.t()}
  def parse(name) when is_binary(name) do
    with :ok <- check_spelling(name),
         :ok <- check_length(name),
         :ok <- check_words(name),
         :ok <- check_windows(name),
         :ok <- check_mix(name),
         :ok <- check_apps(name),
         module = Macro.camelize(name),
         :ok <- check_modules(name, module) do
      {:ok, %__MODULE__{app: name, module: module, title: title(name)}}
    end
  end

  defp check_spelling(""), do: {:error, "the name is empty; #{spelling_rule()}"}

  defp check_spelling(name) do
    if name =~ ~r/\A[a-z][a-z0-9_]*\z/ do
      :ok
    else
      shown = inspect(name, printable_limit: @max_length, limit: @max_length)
      {:error, "#{shown} can't be an app name; #{spelling_rule()}"}
    end
  end

  defp spelling_rule do
    "use lowercase letters (a to z), digits and underscores, starting with a letter, such as my_notes"
  end

  defp check_length(name) when byte_size(name) <= @max_length, do: :ok

  defp check_length(name) do
    {:error, "the name is #{byte_size(name)} characters long; use at most #{@max_length}"}
  end

  defp check_words(name) when name in @reserved_words,
    do: refuse(name, "is a reserved word in Elixir or Erlang")

  defp check_words(_name), do: :ok

  defp check_windows(name) when name in @windows_devices,
    do: refuse(name, "can't be a file or folder name on Windows")

  defp check_windows(_name), do: :ok

  defp check_mix(name) when name in @mix_names,
    do: refuse(name, "already means something to Mix or Erlang's command line")

  defp check_mix(_name), do: :ok

  defp check_apps(name) when name in @apps,
    do: refuse(name, "is already an application that hob, Elixir or Erlang uses")

  defp check_apps(_name), do: :ok

  defp check_modules(name, module) do
    cond do
      String.downcase(module) in @taken_modules ->
        refuse(name, "would create the module #{module}, which is already taken")

      name in @erlang_modules ->
        refuse(name, "is already an Erlang module")

      true ->
        :ok
    end
  end

  defp refuse(name, reason) do
    {:error, "#{inspect(name)} #{reason}; choose another name, such as my_#{name}"}
  end

  defp title(name) do
    name |> String.split("_", trim: true) |> Enum.map_join(" ", &String.capitalize/1)
  end
end
