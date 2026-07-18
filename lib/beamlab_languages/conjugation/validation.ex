defmodule BeamlabLanguages.Conjugation.Validation do
  @moduledoc false

  # Compile-time validation for `priv/data/conjugation/<code>.json` files.
  #
  # `BeamlabLanguages.Conjugation` calls `validate!/2` on each decoded file
  # before transforming it, so an authoring mistake fails the compile with a
  # message naming the file and the exact problem — instead of a cryptic
  # function-clause error deep inside an anonymous loader fn.
  #
  # Structural checks only: required keys, label presence, key uniqueness,
  # person-key number suffixes, tense level type. Cross-file checks (level
  # validity against levels.json, person-key parity across paradigms) live in
  # the test suite, which can see all files at once.

  @label_fields ["key", "label_native", "label_en"]
  @number_suffixes ~w(sg pl du)

  @doc """
  Raises `ArgumentError` naming `path` if `raw` is not a well-formed
  conjugation paradigm. Returns `:ok` otherwise.
  """
  @spec validate!(String.t(), any()) :: :ok
  def validate!(path, raw) when is_map(raw) do
    validate_verb_groups!(path, Map.get(raw, "verb_groups"))
    validate_persons!(path, Map.get(raw, "persons"))
    validate_paradigm!(path, Map.get(raw, "paradigm"))
    :ok
  end

  def validate!(path, _raw), do: fail!(path, "top-level value must be a JSON object")

  defp validate_verb_groups!(_path, nil), do: :ok

  defp validate_verb_groups!(path, groups) when is_list(groups) do
    validate_label_items!(path, groups, "verb_groups")
    validate_unique_keys!(path, groups, "verb_groups")
  end

  defp validate_verb_groups!(path, _groups),
    do: fail!(path, ~s("verb_groups" must be a list or null))

  defp validate_persons!(path, nil), do: fail!(path, ~s("persons" is required))

  defp validate_persons!(path, persons) when is_list(persons) do
    validate_label_items!(path, persons, "persons")
    validate_unique_keys!(path, persons, "persons")

    for person <- persons do
      key = person["key"]

      unless Enum.any?(@number_suffixes, &String.ends_with?(key, &1)) do
        fail!(
          path,
          "person #{inspect(key)} has no grammatical-number suffix " <>
            "(person keys must end in #{Enum.map_join(@number_suffixes, ", ", &inspect/1)})"
        )
      end
    end

    :ok
  end

  defp validate_persons!(path, _persons), do: fail!(path, ~s("persons" must be a list))

  defp validate_paradigm!(path, nil), do: fail!(path, ~s("paradigm" is required))

  defp validate_paradigm!(path, paradigm) when is_map(paradigm) do
    case Map.get(paradigm, "modes") do
      modes when is_list(modes) -> validate_modes!(path, modes)
      nil -> fail!(path, ~s("paradigm.modes" is required))
      _other -> fail!(path, ~s("paradigm.modes" must be a list))
    end
  end

  defp validate_paradigm!(path, _paradigm), do: fail!(path, ~s("paradigm" must be an object))

  defp validate_modes!(path, modes) do
    validate_label_items!(path, modes, "paradigm.modes")
    validate_unique_keys!(path, modes, "paradigm.modes")

    for mode <- modes do
      case Map.get(mode, "tenses") do
        tenses when is_list(tenses) -> validate_tenses!(path, mode["key"], tenses)
        nil -> fail!(path, ~s(mode #{inspect(mode["key"])}: "tenses" is required))
        _other -> fail!(path, ~s(mode #{inspect(mode["key"])}: "tenses" must be a list))
      end
    end

    :ok
  end

  defp validate_tenses!(path, mode_key, tenses) do
    where = "mode #{inspect(mode_key)}.tenses"
    validate_label_items!(path, tenses, where)
    validate_unique_keys!(path, tenses, where)

    for tense <- tenses do
      case Map.get(tense, "level") do
        nil ->
          :ok

        level when is_binary(level) ->
          :ok

        level ->
          fail!(
            path,
            "tense #{inspect(tense["key"])}: \"level\" must be a string, got #{inspect(level)}"
          )
      end
    end

    :ok
  end

  defp validate_label_items!(path, items, where) do
    Enum.each(items, &validate_label_item!(path, &1, where))
  end

  defp validate_label_item!(path, item, where) when is_map(item) do
    for field <- @label_fields do
      case Map.get(item, field) do
        value when is_binary(value) and value != "" ->
          :ok

        nil ->
          fail!(
            path,
            "#{where}: entry #{inspect(Map.get(item, "key", item))} is missing \"#{field}\""
          )

        _other ->
          fail!(
            path,
            "#{where}: entry #{inspect(Map.get(item, "key", item))} has an empty \"#{field}\""
          )
      end
    end

    :ok
  end

  defp validate_label_item!(path, item, where) do
    fail!(path, "#{where}: entry #{inspect(item)} is not an object")
  end

  defp validate_unique_keys!(path, items, where) do
    keys = Enum.map(items, & &1["key"])

    case Enum.uniq(keys -- Enum.uniq(keys)) do
      [] -> :ok
      dups -> fail!(path, "#{where}: duplicate keys #{Enum.map_join(dups, ", ", &inspect/1)}")
    end
  end

  defp fail!(path, message) do
    raise ArgumentError, "invalid conjugation data in #{path}: #{message}"
  end
end
