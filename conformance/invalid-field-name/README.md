# invalid-field-name

A config whose only metadata field is keyed `_subject_id`, and which refers to it consistently in `identifierRef` and `metadataRef`. A reader must refuse it with error code `schema-validation` and produce no records.

A key of `metadataDefinitions` matches `^[A-Za-z][A-Za-z0-9_]{0,62}$`: a letter first, then letters, digits and underscores, at most 63 characters. Readers use the key as the name of a field or attribute in their language, and not every language can hold every string: a MATLAB struct field cannot start with an underscore or exceed 63 characters.

The case exists for readers whose JSON decoder renames such a key before validation sees it. MATLAB `jsondecode` returns `_subject_id` as `x_subject_id`, which passes the pattern, so the MATLAB reader checks the keys against the file text.
