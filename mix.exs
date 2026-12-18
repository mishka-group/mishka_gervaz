defmodule MishkaGervaz.MixProject do
  use Mix.Project

  @version "0.0.15"
  @source_url "https://github.com/mishka-group/mishka_gervaz"

  def project do
    [
      app: :mishka_gervaz,
      version: @version,
      elixir: "~> 1.20",
      start_permanent: Mix.env() == :prod,
      consolidate_protocols: Mix.env() != :dev,
      deps: deps(),
      aliases: aliases(),
      package: package(),
      docs: docs(),
      dialyzer: dialyzer(),
      name: "MishkaGervaz",
      description:
        "Mishka Gervaz is a comprehensive, declarative UI library for the Ash ecosystem — define tables, forms, and data-driven interfaces entirely through DSL, with built-in sorting, filtering, real-time updates, and extensible templates.",
      source_url: @source_url,
      homepage_url: "https://mishka.tools/gervaz",
      elixirc_paths: elixirc_paths(Mix.env()),
      compilers: [:phoenix_live_view] ++ Mix.compilers()
    ]
  end

  def application do
    [
      extra_applications: [:logger]
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      {:decimal, "~> 3.2 and >= 3.2.1"},
      {:spark, "~> 2.7 and >= 2.7.12"},
      {:ash, "~> 3.42 and >= 3.42.1"},
      {:splode, "~> 0.3 and >= 0.3.3"},
      {:gettext, "~> 1.1 and >= 1.1.0"},
      {:phoenix_live_view, "~> 1.2 and >= 1.2.18", optional: true},
      {:ash_phoenix, "~> 2.3 and >= 2.3.27"},
      {:jason, "~> 1.4 and >= 1.4.5"},
      {:html_sanitize_ex, "~> 1.5 and >= 1.5.6"},
      {:ex_doc, "~> 0.40 and >= 0.40.5", only: [:dev, :test], runtime: false},
      {:sourceror, "~> 1.13 and >= 1.13.1", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4 and >= 1.4.9", only: [:dev, :test], runtime: false},
      {:igniter, "~> 0.9 and >= 0.9.0", only: [:dev, :test], runtime: false},
      {:mix_audit, "~> 2.1 and >= 2.1.5", only: [:dev, :test], runtime: false},
      {:ash_archival, "~> 2.0 and >= 2.0.5", only: :test},
      {:lazy_html, "~> 0.1.17", only: :test}
    ]
  end

  defp package do
    [
      maintainers: ["Shahryar Tavakkoli", "Mona Aghili"],
      licenses: ["Apache-2.0"],
      links: %{
        "Mishka Gervaz" => "https://mishka.tools/gervaz",
        "Official document" => "https://mishka.tools/gervaz/docs",
        "GitHub" => @source_url,
        "Changelog" => "#{@source_url}/blob/master/CHANGELOG.md",
        "Sponsor" => "https://github.com/sponsors/mishka-group",
        "Contributors" => "#{@source_url}/graphs/contributors"
      },
      files: ~w(lib priv mix.exs .formatter.exs README.md LICENSE CHANGELOG.md
                usage-rules.md usage-rules documentation)
    ]
  end

  defp docs do
    [
      main: "MishkaGervaz",
      source_ref: "v#{@version}",
      source_url: @source_url,
      # The generated DSL cheat sheets are the reference every `usage-rules/**/*.md` file links
      # to, so they have to be published — `mix docs` regenerates them first (see `aliases/0`).
      extras:
        ["README.md", "usage-rules.md", "CHANGELOG.md"] ++
          Path.wildcard("documentation/**/*.md"),
      groups_for_extras: [
        "DSL Reference": Path.wildcard("documentation/dsls/*.md")
      ],
      groups_for_modules: groups_for_modules()
    ]
  end

  defp groups_for_modules do
    [
      "DSL Extensions": [
        MishkaGervaz.Resource,
        MishkaGervaz.Domain,
        MishkaGervaz.Dsl,
        MishkaGervaz.DomainInfo,
        MishkaGervaz.Dsl.Navigation,
        MishkaGervaz.Entities.MenuGroup
      ],
      Introspection: [
        ~r/^MishkaGervaz\.Resource\.Info(\..+)?$/,
        ~r/^MishkaGervaz\.Domain\.Info(\..+)?$/,
        MishkaGervaz.ResourceInfo
      ],
      Errors: [
        ~r/^MishkaGervaz\.Errors(\..+)?$/
      ],
      "Form — DSL Sections": [
        ~r/^MishkaGervaz\.Form\.Dsl(\..+)?$/
      ],
      "Form — Entities": [
        ~r/^MishkaGervaz\.Form\.Entities(\..+)?$/,
        MishkaGervaz.Form.SubmitMerger
      ],
      "Form — Transformers": [
        ~r/^MishkaGervaz\.Form\.Transformers(\..+)?$/
      ],
      "Form — Verifiers": [
        ~r/^MishkaGervaz\.Form\.Verifiers(\..+)?$/
      ],
      "Form — Behaviours": [
        ~r/^MishkaGervaz\.Form\.Behaviours(\..+)?$/
      ],
      "Form — Field Types": [
        ~r/^MishkaGervaz\.Form\.Types(\..+)?$/
      ],
      "Form — Templates": [
        ~r/^MishkaGervaz\.Form\.Templates(\..+)?$/
      ],
      "Form — Web": [
        ~r/^MishkaGervaz\.Form\.Web(\..+)?$/
      ],
      "Table — DSL Sections": [
        ~r/^MishkaGervaz\.Table\.Dsl(\..+)?$/
      ],
      "Table — Entities": [
        ~r/^MishkaGervaz\.Table\.Entities(\..+)?$/
      ],
      "Table — Transformers": [
        ~r/^MishkaGervaz\.Table\.Transformers(\..+)?$/
      ],
      "Table — Verifiers": [
        ~r/^MishkaGervaz\.Table\.Verifiers(\..+)?$/
      ],
      "Table — Behaviours": [
        ~r/^MishkaGervaz\.Table\.Behaviours(\..+)?$/
      ],
      "Table — Column / Filter / Action Types": [
        ~r/^MishkaGervaz\.Table\.Types(\..+)?$/
      ],
      "Table — Templates": [
        ~r/^MishkaGervaz\.Table\.Templates(\..+)?$/
      ],
      "Table — Web": [
        ~r/^MishkaGervaz\.Table\.Web(\..+)?$/,
        MishkaGervaz.Table.ArchiveMerger
      ],
      "UI Adapters": [
        ~r/^MishkaGervaz\.Behaviours\.UIAdapter$/,
        ~r/^MishkaGervaz\.UIAdapters(\..+)?$/
      ],
      Helpers: [
        MishkaGervaz.Helpers,
        MishkaGervaz.Gettext,
        MishkaGervaz.Messages
      ]
    ]
  end

  defp aliases do
    [
      "spark.formatter": "spark.formatter --extensions MishkaGervaz.Resource,MishkaGervaz.Domain",
      "spark.cheat_sheets":
        "spark.cheat_sheets --extensions MishkaGervaz.Resource,MishkaGervaz.Domain",
      # `usage-rules/**/*.md` links into the cheat sheets by anchor, so they are regenerated
      # before every docs build rather than left to drift behind the schema.
      docs: ["spark.cheat_sheets", "docs", "spark.replace_doc_links"]
    ]
  end

  defp dialyzer do
    [
      plt_add_apps: [:mix]
    ]
  end
end
