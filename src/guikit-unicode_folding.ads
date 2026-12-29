--  Full Unicode case folding for a palette search (Guikit.Palette.
--  Fold_Function) or any case-insensitive match of text a person reads:
--  every script's letters (Привет, Łódź, Ελλάδα), by Ada's own Unicode tables,
--  which need no data. The toolkit's default folds ASCII and Latin-1 only.
--
--  Text is put in one Unicode form first, so a name stored decomposed (é as e
--  and a combining accent, as older Macs write it) matches the composed é a
--  user types. That form takes normalization data, which guikit does not
--  carry: the application supplies Compose (its locale library's NFC), or the
--  identity where it has none.
generic
   --  Text in Unicode's composed form (NFC); may return Text itself.
   --  @param Text UTF-8 input to normalize.
   --  @return Normalized UTF-8 text.
   with function Compose (Text : String) return String;
package Guikit.Unicode_Folding is
   --  Case folding with caller-supplied Unicode normalization.
   --  @formal Compose Normalize UTF-8 to NFC or preserve the input.

   --  Text folded for a case-insensitive match. The result is for comparing
   --  only -- its length can differ from Text's. Bytes that are not UTF-8 are
   --  kept as they are, and the well-formed text around them is folded all
   --  the same: one stray byte (a read cut mid-character) must not cost the
   --  rest its folding.
   --
   --  @param Text Text to fold.
   --  @return Folded text.
   function Fold_Case (Text : String) return String;

end Guikit.Unicode_Folding;
