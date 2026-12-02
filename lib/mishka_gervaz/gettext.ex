defmodule MishkaGervaz.Gettext do
  @moduledoc """
  Default Gettext backend for MishkaGervaz.

  This provides pre-translated UI strings for table components like pagination,
  filters, actions, and states.

  ## Using Your Own Gettext Backend

  Configure your application to use a custom Gettext backend:

      config :mishka_gervaz, :gettext_backend, MyAppWeb.Gettext

  Then copy the translation files from MishkaGervaz to your project's
  `priv/gettext` directory and customize as needed.

  Inside Mishka CMS nothing is configured: with no `:gettext_backend` of its own, MishkaGervaz
  translates through `MishkaCmsCore.Gettext` once the site names its catalog with
  `config :mishka_cms_core, :gettext_backend` (`MishkaGervaz.Messages.backend_for/2`).
  """

  @dialyzer :no_opaque

  use Gettext.Backend, otp_app: :mishka_gervaz, priv: "priv/gettext"
end
