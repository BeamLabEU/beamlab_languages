defmodule BeamlabLanguages.Conjugation do
  @moduledoc false

  # Compile-time loader for verb conjugation paradigms.
  #
  # Each `priv/data/conjugation/<code>.json` file describes one language's
  # paradigm: pedagogical group system, person/pronoun list, and the
  # mode/tense tree. Files are read at compile time and embedded as a
  # module attribute — no runtime file I/O.
  #
  # The public API lives on `BeamlabLanguages` and delegates here.

  @dir Path.join([:code.priv_dir(:beamlab_languages), "data", "conjugation"])

  @files (case File.ls(@dir) do
            {:ok, files} ->
              files
              |> Enum.filter(&String.ends_with?(&1, ".json"))
              |> Enum.sort()

            {:error, _} ->
              []
          end)

  # The directory itself is also an external resource so that ADDING a new
  # <code>.json file changes the directory mtime and triggers recompilation —
  # the per-file resources below only cover files that existed at compile time.
  @external_resource @dir

  for file <- @files do
    @external_resource Path.join(@dir, file)
  end

  to_label_item = fn %{"key" => k, "label_native" => ln, "label_en" => le} ->
    %{key: k, label_native: ln, label_en: le}
  end

  # Grammatical number is encoded in the person key suffix ("1sg" → singular,
  # "3pl" → plural, a future "2du" → dual), so it's derived rather than stored
  # a second time in the data files. Unrecognised suffixes get `nil`.
  number_for_key = fn key ->
    cond do
      String.ends_with?(key, "sg") -> :singular
      String.ends_with?(key, "pl") -> :plural
      String.ends_with?(key, "du") -> :dual
      true -> nil
    end
  end

  to_person = fn %{"key" => k, "label_native" => ln, "label_en" => le} ->
    %{key: k, label_native: ln, label_en: le, number: number_for_key.(k)}
  end

  # Tenses carry an extra `:level` (CEFR / JLPT / HSK key) describing where the
  # tense sits in a curriculum. Absent in the JSON ⇒ `nil` (level unknown).
  to_tense = fn %{"key" => k, "label_native" => ln, "label_en" => le} = tense ->
    %{key: k, label_native: ln, label_en: le, level: Map.get(tense, "level")}
  end

  to_mode = fn %{
                 "key" => k,
                 "label_native" => ln,
                 "label_en" => le,
                 "tenses" => tenses
               } ->
    %{
      key: k,
      label_native: ln,
      label_en: le,
      tenses: Enum.map(tenses, to_tense)
    }
  end

  to_paradigm = fn %{"modes" => modes} ->
    %{modes: Enum.map(modes, to_mode)}
  end

  to_groups = fn
    nil -> nil
    list -> Enum.map(list, to_label_item)
  end

  @data @files
        |> Enum.map(fn file ->
          code = Path.basename(file, ".json")
          path = Path.join(@dir, file)
          raw = path |> File.read!() |> JSON.decode!()
          BeamlabLanguages.Conjugation.Validation.validate!(path, raw)

          {code,
           %{
             verb_groups: to_groups.(raw["verb_groups"]),
             persons: Enum.map(raw["persons"], to_person),
             paradigm: to_paradigm.(raw["paradigm"])
           }}
        end)
        |> Map.new()

  @spec has_paradigm?(String.t()) :: boolean()
  def has_paradigm?(code), do: Map.has_key?(@data, code)

  @spec verb_groups(String.t()) :: [map()] | nil
  def verb_groups(code) do
    case Map.get(@data, code) do
      nil -> nil
      data -> data.verb_groups
    end
  end

  @spec persons(String.t()) :: [map()] | nil
  def persons(code) do
    case Map.get(@data, code) do
      nil -> nil
      data -> data.persons
    end
  end

  @spec paradigm(String.t()) :: map() | nil
  def paradigm(code) do
    case Map.get(@data, code) do
      nil -> nil
      data -> data.paradigm
    end
  end

  @spec tense_level(String.t(), String.t(), String.t()) :: String.t() | nil
  def tense_level(code, mode_key, tense_key) do
    with %{paradigm: %{modes: modes}} <- Map.get(@data, code),
         %{tenses: tenses} <- Enum.find(modes, &(&1.key == mode_key)),
         %{level: level} <- Enum.find(tenses, &(&1.key == tense_key)) do
      level
    else
      _ -> nil
    end
  end
end
