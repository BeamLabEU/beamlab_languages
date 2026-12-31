defmodule BeamlabLanguagesTest do
  use ExUnit.Case, async: true
  doctest BeamlabLanguages

  describe "get/1" do
    test "returns a Language struct for known code" do
      assert %BeamlabLanguages.Language{code: "fr", name: "French"} =
               BeamlabLanguages.get("fr")
    end

    test "returns nil for unknown" do
      assert BeamlabLanguages.get("xx") == nil
    end

    test "collapses BCP 47 input" do
      assert BeamlabLanguages.get("en-US").code == "en"
      assert BeamlabLanguages.get("zh-Hans-CN").code == "zh"
    end

    test "is case-insensitive and trims" do
      assert BeamlabLanguages.get("FR").code == "fr"
      assert BeamlabLanguages.get(" fr ").code == "fr"
    end

    test "returns nil for nil / non-string input" do
      assert BeamlabLanguages.get(nil) == nil
      assert BeamlabLanguages.get(42) == nil
    end
  end

  describe "list/0 and list_codes/0" do
    test "list/0 is sorted by code" do
      codes = BeamlabLanguages.list() |> Enum.map(& &1.code)
      assert codes == Enum.sort(codes)
    end

    test "list_codes/0 is sorted" do
      codes = BeamlabLanguages.list_codes()
      assert codes == Enum.sort(codes)
    end

    test "covers at least 50 languages" do
      assert length(BeamlabLanguages.list()) >= 50
    end
  end

  describe "has_gender?/1" do
    test "returns expected values" do
      assert BeamlabLanguages.has_gender?("fr")
      assert BeamlabLanguages.has_gender?("de")
      refute BeamlabLanguages.has_gender?("en")
      refute BeamlabLanguages.has_gender?("ja")
    end

    test "returns false for unknown / nil / non-string" do
      refute BeamlabLanguages.has_gender?("xx")
      refute BeamlabLanguages.has_gender?(nil)
      refute BeamlabLanguages.has_gender?(42)
    end

    test "normalizes BCP 47 input" do
      assert BeamlabLanguages.has_gender?("fr-CA")
      refute BeamlabLanguages.has_gender?("en-US")
    end
  end

  describe "genders/1" do
    test "returns expected lists" do
      assert BeamlabLanguages.genders("fr") == ["m", "f"]
      assert BeamlabLanguages.genders("de") == ["m", "f", "n"]
      assert BeamlabLanguages.genders("en") == []
    end

    test "pins the c-gender languages and the Norwegian three-gender analysis" do
      assert BeamlabLanguages.genders("da") == ["c", "n"]
      assert BeamlabLanguages.genders("nl") == ["c", "n"]
      assert BeamlabLanguages.genders("sv") == ["c", "n"]
      # "no" covers Bokmål and Nynorsk, both standardly analysed with three
      # genders (feminine optionally merges with masculine in Bokmål, but it
      # is not a common/neuter system like Danish/Swedish). Docs and data
      # must agree on this — see dev_docs/2026-07-18-library-review.md (Q1).
      assert BeamlabLanguages.genders("no") == ["m", "f", "n"]
    end

    test "returns [] for unknown / nil" do
      assert BeamlabLanguages.genders("xx") == []
      assert BeamlabLanguages.genders(nil) == []
    end
  end

  describe "direction/1" do
    test "returns :rtl for RTL scripts" do
      assert BeamlabLanguages.direction("ar") == :rtl
      assert BeamlabLanguages.direction("he") == :rtl
      assert BeamlabLanguages.direction("fa") == :rtl
      assert BeamlabLanguages.direction("ur") == :rtl
    end

    test "returns :ltr for LTR languages and unknown codes" do
      assert BeamlabLanguages.direction("en") == :ltr
      assert BeamlabLanguages.direction("fr") == :ltr
      assert BeamlabLanguages.direction("xx") == :ltr
      assert BeamlabLanguages.direction(nil) == :ltr
    end
  end

  describe "name/1 and native_name/1" do
    test "returns canonical English names" do
      assert BeamlabLanguages.name("fr") == "French"
      assert BeamlabLanguages.name("ja") == "Japanese"
      assert BeamlabLanguages.name("ar") == "Arabic"
    end

    test "returns endonyms" do
      assert BeamlabLanguages.native_name("fr") == "Français"
      assert BeamlabLanguages.native_name("ja") == "日本語"
      assert BeamlabLanguages.native_name("de") == "Deutsch"
    end

    test "returns nil for unknown" do
      assert BeamlabLanguages.name("xx") == nil
      assert BeamlabLanguages.native_name("xx") == nil
    end
  end

  describe "normalize/1" do
    test "strips dialect and lowercases" do
      assert BeamlabLanguages.normalize("en-US") == "en"
      assert BeamlabLanguages.normalize("FR") == "fr"
      assert BeamlabLanguages.normalize("zh-Hans-CN") == "zh"
    end

    test "accepts underscore separator" do
      assert BeamlabLanguages.normalize("en_US") == "en"
    end

    test "trims whitespace" do
      assert BeamlabLanguages.normalize("  fr  ") == "fr"
    end

    test "returns nil for empty / non-alpha / nil" do
      assert BeamlabLanguages.normalize("") == nil
      assert BeamlabLanguages.normalize(nil) == nil
      assert BeamlabLanguages.normalize("123") == nil
      assert BeamlabLanguages.normalize("a") == nil
      assert BeamlabLanguages.normalize("eng") == nil
    end

    test "does not validate that the base is a known language" do
      # normalize/1 only extracts a base — it does NOT check membership.
      # That's get/1 / known?/1's job.
      assert BeamlabLanguages.normalize("xx") == "xx"
    end

    test "maps nb / nn to no" do
      assert BeamlabLanguages.normalize("nb") == "no"
      assert BeamlabLanguages.normalize("nn") == "no"
      assert BeamlabLanguages.normalize("nb-NO") == "no"
      assert BeamlabLanguages.normalize("NN_no") == "no"
    end
  end

  describe "Norwegian aliases" do
    test "nb / nn resolve through the rest of the API" do
      assert BeamlabLanguages.get("nb-NO").code == "no"
      assert BeamlabLanguages.name("nn") == "Norwegian"
      assert BeamlabLanguages.known?("nb")
    end
  end

  describe "deprecated / legacy code aliases" do
    test "Java legacy codes collapse to their canonical entries" do
      assert BeamlabLanguages.normalize("iw") == "he"
      assert BeamlabLanguages.normalize("iw_IL") == "he"
      assert BeamlabLanguages.normalize("in") == "id"
      assert BeamlabLanguages.normalize("in-ID") == "id"
    end

    test "removed ISO code mo collapses to ro" do
      assert BeamlabLanguages.normalize("mo") == "ro"
      assert BeamlabLanguages.normalize("mo-MD") == "ro"
    end

    test "aliases resolve through the rest of the API" do
      assert BeamlabLanguages.name("iw") == "Hebrew"
      assert BeamlabLanguages.direction("iw_IL") == :rtl
      assert BeamlabLanguages.name("in") == "Indonesian"
      assert BeamlabLanguages.name("mo") == "Romanian"
      assert BeamlabLanguages.known?("iw")
    end

    test "skipped legacy codes stay unmapped" do
      # "ji" (Yiddish) has no curated "yi" entry; "sh" is ambiguous between sr/hr.
      assert BeamlabLanguages.normalize("ji") == "ji"
      refute BeamlabLanguages.known?("ji")
      assert BeamlabLanguages.normalize("sh") == "sh"
      refute BeamlabLanguages.known?("sh")
    end
  end

  describe "Filipino alias" do
    test "fil collapses to Tagalog, with region tags and sloppy casing" do
      for input <- ["fil", "fil-PH", "fil_PH", " FIL "] do
        assert BeamlabLanguages.normalize(input) == "tl"
      end

      assert BeamlabLanguages.name("fil-PH") == "Tagalog"
      assert BeamlabLanguages.known?("fil")
    end

    test "other 3-letter codes are still rejected" do
      assert BeamlabLanguages.normalize("tgl") == nil
      assert BeamlabLanguages.normalize("fra-FR") == nil
    end
  end

  describe "known?/1" do
    test "returns true for known codes" do
      assert BeamlabLanguages.known?("fr")
      assert BeamlabLanguages.known?("en-US")
    end

    test "returns false for unknown / nil" do
      refute BeamlabLanguages.known?("xx")
      refute BeamlabLanguages.known?(nil)
      refute BeamlabLanguages.known?("")
    end
  end

  describe "has_verb_conjugation?/1" do
    test "returns true for languages with a curated paradigm" do
      assert BeamlabLanguages.has_verb_conjugation?("fr")
    end

    test "returns false for analytic / uncurated languages" do
      refute BeamlabLanguages.has_verb_conjugation?("zh")
      refute BeamlabLanguages.has_verb_conjugation?("sv")
      refute BeamlabLanguages.has_verb_conjugation?("ja")
    end

    test "returns false for unknown / nil / non-string" do
      refute BeamlabLanguages.has_verb_conjugation?("xx")
      refute BeamlabLanguages.has_verb_conjugation?(nil)
      refute BeamlabLanguages.has_verb_conjugation?(42)
    end

    test "normalizes BCP 47 input" do
      assert BeamlabLanguages.has_verb_conjugation?("fr-CA")
      assert BeamlabLanguages.has_verb_conjugation?("FR")
      assert BeamlabLanguages.has_verb_conjugation?(" fr ")
    end
  end

  describe "verb_groups/1" do
    test "returns the French group system" do
      groups = BeamlabLanguages.verb_groups("fr")
      assert length(groups) == 3
      assert Enum.map(groups, & &1.key) == ["1", "2", "3"]
      assert hd(groups).label_native =~ "groupe"
      assert hd(groups).label_en =~ "group"
    end

    test "returns nil for languages without a curated paradigm" do
      assert BeamlabLanguages.verb_groups("zh") == nil
      assert BeamlabLanguages.verb_groups("sv") == nil
    end

    test "returns nil for unknown / nil" do
      assert BeamlabLanguages.verb_groups("xx") == nil
      assert BeamlabLanguages.verb_groups(nil) == nil
    end

    test "normalizes BCP 47 input" do
      assert BeamlabLanguages.verb_groups("fr-CA") == BeamlabLanguages.verb_groups("fr")
    end
  end

  describe "persons/1" do
    test "returns the French six-person list" do
      persons = BeamlabLanguages.persons("fr")
      assert length(persons) == 6
      assert Enum.map(persons, & &1.key) == ["1sg", "2sg", "3sg", "1pl", "2pl", "3pl"]
      assert hd(persons) == %{key: "1sg", label_native: "je", label_en: "I", number: :singular}
    end

    test "tags each person with grammatical number derived from the key" do
      numbers = BeamlabLanguages.persons("fr") |> Enum.map(& &1.number)
      assert numbers == [:singular, :singular, :singular, :plural, :plural, :plural]
    end

    test "every entry has both native and English labels" do
      for p <- BeamlabLanguages.persons("fr") do
        assert is_binary(p.label_native) and p.label_native != ""
        assert is_binary(p.label_en) and p.label_en != ""
      end
    end

    test "returns nil for uncurated / unknown" do
      assert BeamlabLanguages.persons("zh") == nil
      assert BeamlabLanguages.persons("xx") == nil
      assert BeamlabLanguages.persons(nil) == nil
    end
  end

  describe "persons/2" do
    test "filters by number, preserving teaching order" do
      assert ["1sg", "2sg", "3sg"] =
               BeamlabLanguages.persons("fr", number: :singular) |> Enum.map(& &1.key)

      assert ["1pl", "2pl", "3pl"] =
               BeamlabLanguages.persons("it", number: :plural) |> Enum.map(& &1.key)
    end

    test "with no :number option behaves like persons/1" do
      assert BeamlabLanguages.persons("fr", []) == BeamlabLanguages.persons("fr")
    end

    test "returns [] when no person matches the requested number" do
      assert BeamlabLanguages.persons("fr", number: :dual) == []
    end

    test "returns nil for uncurated / unknown, like persons/1" do
      assert BeamlabLanguages.persons("zh", number: :singular) == nil
      assert BeamlabLanguages.persons("xx", number: :plural) == nil
      assert BeamlabLanguages.persons(nil, number: :singular) == nil
    end

    test "treats non-keyword opts as no filter instead of raising" do
      assert BeamlabLanguages.persons("fr", :singular) == BeamlabLanguages.persons("fr")
      assert BeamlabLanguages.persons("fr", nil) == BeamlabLanguages.persons("fr")
      assert BeamlabLanguages.persons("fr", [:singular]) == BeamlabLanguages.persons("fr")
      assert BeamlabLanguages.persons("xx", :singular) == nil
    end
  end

  describe "reflexive?/2" do
    test "detects French pronominal infinitives" do
      assert BeamlabLanguages.reflexive?("fr", "se laver")
      assert BeamlabLanguages.reflexive?("fr", "se souvenir")
      assert BeamlabLanguages.reflexive?("fr", "s'appeler")
      assert BeamlabLanguages.reflexive?("fr", "s'asseoir")
    end

    test "does not treat non-reflexive French verbs starting with 'se' as reflexive" do
      refute BeamlabLanguages.reflexive?("fr", "semer")
      refute BeamlabLanguages.reflexive?("fr", "sentir")
      refute BeamlabLanguages.reflexive?("fr", "servir")
      refute BeamlabLanguages.reflexive?("fr", "manger")
    end

    test "detects Italian -rsi infinitives the French rule would miss" do
      assert BeamlabLanguages.reflexive?("it", "chiamarsi")
      assert BeamlabLanguages.reflexive?("it", "alzarsi")
      assert BeamlabLanguages.reflexive?("it", "mettersi")
      assert BeamlabLanguages.reflexive?("it", "vestirsi")
    end

    test "does not treat non-reflexive Italian verbs as reflexive" do
      refute BeamlabLanguages.reflexive?("it", "parlare")
      refute BeamlabLanguages.reflexive?("it", "credere")
      refute BeamlabLanguages.reflexive?("it", "se laver")
    end

    test "lowercases and trims the lemma" do
      assert BeamlabLanguages.reflexive?("fr", "  Se Laver ")
      assert BeamlabLanguages.reflexive?("it", "Chiamarsi")
    end

    test "normalizes the language code" do
      assert BeamlabLanguages.reflexive?("FR", "se laver")
      assert BeamlabLanguages.reflexive?("it-IT", "chiamarsi")
    end

    test "returns false for languages without a curated reflexive rule" do
      refute BeamlabLanguages.reflexive?("en", "wash oneself")
      refute BeamlabLanguages.reflexive?("de", "sich waschen")
    end

    test "returns false for unknown / nil codes and non-string lemmas" do
      refute BeamlabLanguages.reflexive?("xx", "se laver")
      refute BeamlabLanguages.reflexive?(nil, "se laver")
      refute BeamlabLanguages.reflexive?("fr", nil)
      refute BeamlabLanguages.reflexive?("fr", 42)
    end
  end

  describe "conjugation_paradigm/1" do
    test "returns the French paradigm shape" do
      paradigm = BeamlabLanguages.conjugation_paradigm("fr")
      assert is_map(paradigm)
      assert is_list(paradigm.modes)

      assert Enum.map(paradigm.modes, & &1.key) ==
               ["indicatif", "subjonctif", "conditionnel", "imperatif"]
    end

    test "indicatif has 8 tenses in teaching order" do
      [indicatif | _] = BeamlabLanguages.conjugation_paradigm("fr").modes
      assert indicatif.label_native == "Indicatif"
      assert indicatif.label_en == "Indicative"

      assert Enum.map(indicatif.tenses, & &1.key) == [
               "present",
               "passe_compose",
               "imparfait",
               "futur_simple",
               "plus_que_parfait",
               "futur_anterieur",
               "passe_simple",
               "passe_anterieur"
             ]
    end

    test "every mode and tense has both native and English labels" do
      for mode <- BeamlabLanguages.conjugation_paradigm("fr").modes do
        assert is_binary(mode.label_native) and mode.label_native != ""
        assert is_binary(mode.label_en) and mode.label_en != ""

        for tense <- mode.tenses do
          assert is_binary(tense.key) and tense.key != ""
          assert is_binary(tense.label_native) and tense.label_native != ""
          assert is_binary(tense.label_en) and tense.label_en != ""
        end
      end
    end

    test "every French tense has a CEFR level" do
      cefr = BeamlabLanguages.levels("cefr")

      for mode <- BeamlabLanguages.conjugation_paradigm("fr").modes,
          tense <- mode.tenses do
        assert tense.level in cefr,
               "#{mode.key}/#{tense.key} has bad level: #{inspect(tense.level)}"
      end
    end

    test "returns nil for uncurated / unknown" do
      assert BeamlabLanguages.conjugation_paradigm("zh") == nil
      assert BeamlabLanguages.conjugation_paradigm("xx") == nil
      assert BeamlabLanguages.conjugation_paradigm(nil) == nil
    end

    test "has_verb_conjugation? agrees with conjugation_paradigm" do
      for code <- BeamlabLanguages.list_codes() do
        assert BeamlabLanguages.has_verb_conjugation?(code) ==
                 (BeamlabLanguages.conjugation_paradigm(code) != nil)
      end
    end
  end

  describe "tense_level/3" do
    test "returns the CEFR level for a known tense" do
      assert BeamlabLanguages.tense_level("fr", "indicatif", "present") == "A1"
      assert BeamlabLanguages.tense_level("fr", "subjonctif", "present") == "B1"
      assert BeamlabLanguages.tense_level("fr", "subjonctif", "imparfait") == "C2"
    end

    test "normalizes the code" do
      assert BeamlabLanguages.tense_level("fr-FR", "indicatif", "present") == "A1"
    end

    test "agrees with the paradigm tree" do
      for mode <- BeamlabLanguages.conjugation_paradigm("fr").modes,
          tense <- mode.tenses do
        assert BeamlabLanguages.tense_level("fr", mode.key, tense.key) == tense.level
      end
    end

    test "returns nil for unknown mode, tense, or language" do
      assert BeamlabLanguages.tense_level("fr", "indicatif", "nonexistent") == nil
      assert BeamlabLanguages.tense_level("fr", "nonexistent", "present") == nil
      assert BeamlabLanguages.tense_level("zh", "indicatif", "present") == nil
      assert BeamlabLanguages.tense_level("xx", "indicatif", "present") == nil
      assert BeamlabLanguages.tense_level(nil, "indicatif", "present") == nil
    end
  end

  describe "Italian paradigm" do
    test "has_verb_conjugation?/1 is true for it" do
      assert BeamlabLanguages.has_verb_conjugation?("it")
    end

    test "verb_groups/1 returns the three conjugations" do
      groups = BeamlabLanguages.verb_groups("it")
      assert length(groups) == 3
      assert Enum.map(groups, & &1.key) == ["1", "2", "3"]
      assert hd(groups).label_native =~ "coniugazione"
      assert hd(groups).label_en =~ "conjugation"
    end

    test "paradigm has four modes in teaching order" do
      paradigm = BeamlabLanguages.conjugation_paradigm("it")

      assert Enum.map(paradigm.modes, & &1.key) ==
               ["indicativo", "congiuntivo", "condizionale", "imperativo"]
    end

    test "indicativo has 8 tenses in teaching order" do
      [indicativo | _] = BeamlabLanguages.conjugation_paradigm("it").modes

      assert Enum.map(indicativo.tenses, & &1.key) == [
               "presente",
               "passato_prossimo",
               "imperfetto",
               "futuro_semplice",
               "trapassato_prossimo",
               "futuro_anteriore",
               "passato_remoto",
               "trapassato_remoto"
             ]
    end

    test "A1 tenses match the consumer seed scope (load-bearing)" do
      # Langust's A1 generation selects exactly the A1-levelled tenses —
      # indicativo/presente and imperativo/presente must stay A1.
      assert BeamlabLanguages.tense_level("it", "indicativo", "presente") == "A1"
      assert BeamlabLanguages.tense_level("it", "imperativo", "presente") == "A1"
    end
  end

  describe "English paradigm" do
    test "has_verb_conjugation?/1 is true for en" do
      assert BeamlabLanguages.has_verb_conjugation?("en")
      assert BeamlabLanguages.has_verb_conjugation?("en-US")
    end

    test "verb_groups/1 returns regular and irregular" do
      assert [%{key: "regular"}, %{key: "irregular"}] = BeamlabLanguages.verb_groups("en")
    end

    test "paradigm has three modes in teaching order" do
      assert [%{key: "indicative"}, %{key: "conditional"}, %{key: "imperative"}] =
               BeamlabLanguages.conjugation_paradigm("en").modes
    end

    test "tense keys are pinned in teaching order (load-bearing)" do
      # A consumer app relies on these keys — renaming one is a breaking change.
      tense_keys =
        for mode <- BeamlabLanguages.conjugation_paradigm("en").modes do
          {mode.key, Enum.map(mode.tenses, & &1.key)}
        end

      assert tense_keys == [
               {"indicative",
                [
                  "present_simple",
                  "present_continuous",
                  "past_simple",
                  "future_simple",
                  "present_perfect",
                  "past_continuous",
                  "present_perfect_continuous",
                  "past_perfect",
                  "future_continuous",
                  "future_perfect",
                  "past_perfect_continuous"
                ]},
               {"conditional", ["present", "perfect"]},
               {"imperative", ["present"]}
             ]
    end

    test "every tense has a CEFR level" do
      cefr = BeamlabLanguages.levels("cefr")

      for mode <- BeamlabLanguages.conjugation_paradigm("en").modes,
          tense <- mode.tenses do
        assert tense.level in cefr,
               "#{mode.key}/#{tense.key} has bad level: #{inspect(tense.level)}"
      end
    end
  end

  describe "Dutch paradigm" do
    test "has_verb_conjugation?/1 is true for nl" do
      assert BeamlabLanguages.has_verb_conjugation?("nl")
      assert BeamlabLanguages.has_verb_conjugation?("nl-BE")
    end

    test "verb_groups/1 returns regelmatig and onregelmatig" do
      assert [%{key: "regelmatig"}, %{key: "onregelmatig"}] = BeamlabLanguages.verb_groups("nl")
    end

    test "paradigm has three modes in teaching order" do
      assert [%{key: "indicatief"}, %{key: "voorwaardelijk"}, %{key: "imperatief"}] =
               BeamlabLanguages.conjugation_paradigm("nl").modes
    end

    test "tense keys are pinned in teaching order (load-bearing)" do
      # A consumer app relies on these keys — renaming one is a breaking change.
      tense_keys =
        for mode <- BeamlabLanguages.conjugation_paradigm("nl").modes do
          {mode.key, Enum.map(mode.tenses, & &1.key)}
        end

      assert tense_keys == [
               {"indicatief",
                [
                  "tegenwoordige_tijd",
                  "voltooid_tegenwoordige_tijd",
                  "verleden_tijd",
                  "toekomende_tijd",
                  "voltooid_verleden_tijd",
                  "voltooid_toekomende_tijd"
                ]},
               {"voorwaardelijk", ["tegenwoordige_tijd", "voltooid"]},
               {"imperatief", ["tegenwoordige_tijd"]}
             ]
    end

    test "every tense has a CEFR level" do
      cefr = BeamlabLanguages.levels("cefr")

      for mode <- BeamlabLanguages.conjugation_paradigm("nl").modes,
          tense <- mode.tenses do
        assert tense.level in cefr,
               "#{mode.key}/#{tense.key} has bad level: #{inspect(tense.level)}"
      end
    end
  end

  describe "conjugation data integrity (all paradigms)" do
    defp paradigm_files do
      [:code.priv_dir(:beamlab_languages), "data", "conjugation"]
      |> Path.join()
      |> File.ls!()
      |> Enum.filter(&String.ends_with?(&1, ".json"))
      |> Enum.map(&Path.basename(&1, ".json"))
      |> Enum.sort()
    end

    test "there is at least one paradigm file" do
      assert paradigm_files() != []
    end

    test "every conjugation file code is a known language" do
      for code <- paradigm_files() do
        assert BeamlabLanguages.known?(code),
               "conjugation/#{code}.json has no entry in languages.json"
      end
    end

    test "has_verb_conjugation?/1 is true exactly for the file-backed codes" do
      files = paradigm_files()

      for code <- BeamlabLanguages.list_codes() do
        assert BeamlabLanguages.has_verb_conjugation?(code) == code in files
      end
    end

    test "person keys are identical across paradigms and carry a number" do
      key_lists =
        for code <- paradigm_files() do
          code |> BeamlabLanguages.persons() |> Enum.map(& &1.key)
        end

      assert key_lists |> Enum.uniq() |> length() == 1

      for code <- paradigm_files(), person <- BeamlabLanguages.persons(code) do
        assert person.number in [:singular, :plural, :dual],
               "#{code}/#{person.key} has no recognisable number suffix"
      end
    end

    test "every label entry in every paradigm is non-empty" do
      for code <- paradigm_files() do
        for group <- BeamlabLanguages.verb_groups(code) || [] do
          assert group.key != "" and group.label_native != "" and group.label_en != ""
        end

        for person <- BeamlabLanguages.persons(code) || [] do
          assert person.key != "" and person.label_native != "" and person.label_en != ""
        end

        for mode <- BeamlabLanguages.conjugation_paradigm(code).modes do
          assert mode.key != "" and mode.label_native != "" and mode.label_en != ""

          for tense <- mode.tenses do
            assert tense.key != "" and tense.label_native != "" and tense.label_en != ""
          end
        end
      end
    end

    test "every tense level is valid in the language's level system" do
      for code <- paradigm_files() do
        valid = BeamlabLanguages.language_levels(code)

        for mode <- BeamlabLanguages.conjugation_paradigm(code).modes,
            tense <- mode.tenses do
          assert tense.level == nil or tense.level in valid,
                 "#{code}/#{mode.key}/#{tense.key} has bad level: #{inspect(tense.level)}"
        end
      end
    end

    test "tenses within a mode are ordered by level" do
      for code <- paradigm_files() do
        ladder = BeamlabLanguages.language_levels(code)

        for mode <- BeamlabLanguages.conjugation_paradigm(code).modes do
          ranks =
            for %{level: level} when level != nil <- mode.tenses do
              Enum.find_index(ladder, &(&1 == level))
            end

          assert ranks == Enum.sort(ranks),
                 "#{code}/#{mode.key} tenses step back down in level"
        end
      end
    end
  end

  describe "Conjugation.Validation.validate!/2" do
    alias BeamlabLanguages.Conjugation.Validation

    @valid %{
      "verb_groups" => nil,
      "persons" => [
        %{"key" => "1sg", "label_native" => "je", "label_en" => "I"},
        %{"key" => "1pl", "label_native" => "nous", "label_en" => "we"}
      ],
      "paradigm" => %{
        "modes" => [
          %{
            "key" => "indicatif",
            "label_native" => "Indicatif",
            "label_en" => "Indicative",
            "tenses" => [
              %{
                "key" => "present",
                "label_native" => "Présent",
                "label_en" => "Present",
                "level" => "A1"
              }
            ]
          }
        ]
      }
    }

    defp assert_invalid(raw, pattern) do
      assert_raise ArgumentError, pattern, fn ->
        Validation.validate!("test.json", raw)
      end
    end

    test "accepts the shipped paradigm files" do
      for file <- Path.wildcard("priv/data/conjugation/*.json") do
        raw = file |> File.read!() |> JSON.decode!()
        assert Validation.validate!(file, raw) == :ok
      end
    end

    test "accepts a minimal valid paradigm" do
      assert Validation.validate!("test.json", @valid) == :ok
    end

    test "rejects a non-object top level" do
      assert_invalid([], ~r/test\.json.*JSON object/)
    end

    test "rejects missing persons and missing paradigm" do
      assert_invalid(Map.delete(@valid, "persons"), ~r/test\.json.*"persons" is required/)
      assert_invalid(Map.delete(@valid, "paradigm"), ~r/test\.json.*"paradigm" is required/)
    end

    test "rejects non-list verb_groups" do
      assert_invalid(
        %{@valid | "verb_groups" => "none"},
        ~r/"verb_groups" must be a list or null/
      )
    end

    test "rejects a label item missing label_en, naming the entry" do
      bad = %{"key" => "2sg", "label_native" => "tu"}
      raw = put_in(@valid, ["persons"], [bad])

      assert_invalid(raw, ~r/test\.json.*persons.*"2sg".*"label_en"/)
    end

    test "rejects duplicate person and tense keys" do
      dup_person = %{"key" => "1sg", "label_native" => "je", "label_en" => "I"}
      raw = put_in(@valid, ["persons"], @valid["persons"] ++ [dup_person])
      assert_invalid(raw, ~r/persons: duplicate keys "1sg"/)

      dup_tense = %{"key" => "present", "label_native" => "Présent", "label_en" => "Present"}
      tenses = @valid["paradigm"]["modes"] |> hd() |> Map.get("tenses")
      raw = put_in(@valid, ["paradigm", "modes", Access.at(0), "tenses"], tenses ++ [dup_tense])
      assert_invalid(raw, ~r/tenses: duplicate keys "present"/)
    end

    test "rejects a person key without a number suffix" do
      bad = %{"key" => "1xx", "label_native" => "x", "label_en" => "x"}
      raw = put_in(@valid, ["persons"], [bad])
      assert_invalid(raw, ~r/person "1xx" has no grammatical-number suffix/)
    end

    test "rejects a non-string tense level" do
      bad_tense = %{
        "key" => "past",
        "label_native" => "Passé",
        "label_en" => "Past",
        "level" => 3
      }

      raw = put_in(@valid, ["paradigm", "modes", Access.at(0), "tenses"], [bad_tense])
      assert_invalid(raw, ~r/tense "past": "level" must be a string/)
    end

    test "accepts a tense without a level" do
      tense = %{"key" => "past", "label_native" => "Passé", "label_en" => "Past"}
      raw = put_in(@valid, ["paradigm", "modes", Access.at(0), "tenses"], [tense])
      assert Validation.validate!("test.json", raw) == :ok
    end
  end

  describe "data integrity" do
    test "every entry has every required field, well-formed" do
      for lang <- BeamlabLanguages.list() do
        assert is_binary(lang.code) and byte_size(lang.code) == 2,
               "bad code: #{inspect(lang.code)}"

        assert is_binary(lang.name) and lang.name != ""
        assert is_binary(lang.native_name) and lang.native_name != ""
        assert lang.direction in [:ltr, :rtl]
        assert is_boolean(lang.has_gender)
        assert is_list(lang.genders)
        if lang.has_gender, do: assert(lang.genders != [])
        if not lang.has_gender, do: assert(lang.genders == [])
      end
    end

    test "codes are unique" do
      codes = BeamlabLanguages.list_codes()
      assert length(codes) == length(Enum.uniq(codes))
    end
  end

  describe "level_systems/0" do
    test "returns sorted list of known systems" do
      assert BeamlabLanguages.level_systems() == ["cefr", "hsk", "jlpt"]
    end
  end

  describe "levels/1" do
    test "returns CEFR levels in pedagogical order" do
      assert BeamlabLanguages.levels("cefr") == ["A1", "A2", "B1", "B2", "C1", "C2"]
    end

    test "returns JLPT levels in pedagogical order" do
      assert BeamlabLanguages.levels("jlpt") == ["N5", "N4", "N3", "N2", "N1"]
    end

    test "returns HSK levels in pedagogical order" do
      assert BeamlabLanguages.levels("hsk") == ["HSK1", "HSK2", "HSK3", "HSK4", "HSK5", "HSK6"]
    end

    test "returns [] for unknown system" do
      assert BeamlabLanguages.levels("unknown") == []
    end
  end

  describe "level_system_label/1" do
    test "returns labels for known systems" do
      assert BeamlabLanguages.level_system_label("cefr") == "CEFR"
      assert BeamlabLanguages.level_system_label("jlpt") == "JLPT"
      assert BeamlabLanguages.level_system_label("hsk") == "HSK"
    end

    test "returns nil for unknown system" do
      assert BeamlabLanguages.level_system_label("unknown") == nil
    end
  end

  describe "level_info/2" do
    test "returns metadata for known system and level" do
      assert BeamlabLanguages.level_info("cefr", "A1") == %{
               key: "A1",
               label: "A1",
               description: "Beginner"
             }

      assert BeamlabLanguages.level_info("jlpt", "N1") == %{
               key: "N1",
               label: "N1",
               description: "Advanced"
             }

      assert BeamlabLanguages.level_info("hsk", "HSK3") == %{
               key: "HSK3",
               label: "HSK 3",
               description: "Intermediate"
             }
    end

    test "returns nil for unknown system" do
      assert BeamlabLanguages.level_info("unknown", "A1") == nil
    end

    test "returns nil for unknown level" do
      assert BeamlabLanguages.level_info("cefr", "Z9") == nil
    end
  end
end
