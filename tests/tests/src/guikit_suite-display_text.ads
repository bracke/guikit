with AUnit.Test_Suites;

package Guikit_Suite.Display_Text is
   --  Regression tests for display text.

   --  Tests for Guikit.Display_Text: sizes, grouped numbers, digits, dates
   --  and relative times in English, German and Arabic, and the local
   --  calendar-day count.
   --
   --  @return Test suite for Guikit.Display_Text.
   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Guikit_Suite.Display_Text;
