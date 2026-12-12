with AUnit;
with AUnit.Assertions;
with AUnit.Test_Cases;

with Ada.Strings.UTF_Encoding.Wide_Wide_Strings;

with Guikit.Unicode_Folding;

--  Folds text through two instances: one with no normalization data (the
--  identity), one whose Compose joins "e" and a combining acute into "é", as
--  NFC does.
package body Guikit_Suite.Unicode_Folding is

   use AUnit.Assertions;

   function Identity (Text : String) return String is (Text);

   --  Text as UTF-8: the source's own literals are decoded by -gnatW8.
   function U (Text : Wide_Wide_String) return String is (Ada.Strings.UTF_Encoding.Wide_Wide_Strings.Encode (Text));

   Acute    : constant String := [Character'Val (16#CC#), Character'Val (16#81#)];  --  U+0301
   E_Acute  : constant String := [Character'Val (16#C3#), Character'Val (16#A9#)];  --  é

   function Compose_E_Acute (Text : String) return String is
   begin
      for I in Text'First .. Text'Last - 2 loop
         if Text (I) = 'e' and then Text (I + 1 .. I + 2) = Acute then
            return Text (Text'First .. I - 1) & E_Acute & Compose_E_Acute (Text (I + 3 .. Text'Last));
         end if;
      end loop;
      return Text;
   end Compose_E_Acute;

   package Plain is new Guikit.Unicode_Folding (Identity);
   package Composing is new Guikit.Unicode_Folding (Compose_E_Acute);

   type Folding_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : Folding_Test_Case) return AUnit.Message_String;
   overriding procedure Register_Tests (T : in out Folding_Test_Case);

   procedure Test_Fold (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding function Name (T : Folding_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("guikit unicode case folding");
   end Name;

   overriding procedure Register_Tests (T : in out Folding_Test_Case) is
   begin
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Fold'Access, "every script folds, the composed form is matched, stray bytes are kept");
   end Register_Tests;

   procedure Test_Fold (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Plain.Fold_Case ("Firefox") = "firefox", "ASCII");
      Assert (Plain.Fold_Case (U ("ПРИВЕТ")) = U ("привет"), "Cyrillic");
      Assert (Plain.Fold_Case (U ("ΕΛΛΆΔΑ")) = U ("ελλάδα"), "Greek");
      Assert (Plain.Fold_Case (U ("ŁÓDŹ")) = U ("łódź"), "Latin beyond Latin-1");
      Assert (Composing.Fold_Case ("Cafe" & Acute) = Composing.Fold_Case (U ("CAFé")),
              "a decomposed e-acute matches the composed one when Compose composes");
      Assert (Plain.Fold_Case ("cafe" & Acute) /= Plain.Fold_Case (U ("café")),
              "and does not without normalization data");
      Assert (Plain.Fold_Case ("AB" & Character'Val (16#FF#) & U ("ÄÖ")) = "ab" & Character'Val (16#FF#) & U ("äö"),
              "a byte that is no UTF-8 is kept, and the text around it folds");
   end Test_Fold;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Folding_Test_Case));
      return Result;
   end Suite;

end Guikit_Suite.Unicode_Folding;
