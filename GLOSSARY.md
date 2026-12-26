# Glossary

One word for one thing.

| Word | Meaning |
|---|---|
| Project | the app that uses this library; the CMS is one of many |
| Table, Form | what the `mishka_gervaz` block of an Ash resource declares, and the LiveComponent that draws it (`MishkaGervaz.Table.Web.Live`, `MishkaGervaz.Form.Web.Live`) |
| Domain defaults | what the block of an Ash domain says once for the tables and forms of its resources |
| Identity | the name and route a table or form is known by |
| Source | which Ash actions a table or form reads and writes with, and for whom |
| Column, Filter, Row action | a value a table shows, what narrows its rows, what a person can do with one row |
| Bulk action | an action on the rows a person picked |
| Field, Group, Step | an input of a form; fields drawn together; a page of a form with several |
| Type | the module that parses and draws one kind of column, filter, action or field |
| Template | the module that lays out a whole table or form |
| UI adapter | the module that draws each control; every look comes from it |
| Master | a user who sees every tenant's rows; `MishkaGervaz.Helpers.master_user?/1` says who is one, and an action pair is `{master, tenant}` |
| Clock | the time zone a person reads and types times in, UTC unless the application names one (`MishkaGervaz.Clock`); what is stored is always UTC |
| Declared, not wired | an option the DSL takes and nothing reads yet; `usage-rules/troubleshooting.md` lists them |
