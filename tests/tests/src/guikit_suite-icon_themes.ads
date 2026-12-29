with AUnit.Test_Suites;

package Guikit_Suite.Icon_Themes is
   --  Regression tests for icon themes.

   --  Tests for Guikit.Icon_Themes: theme reading, size matching, inheritance,
   --  the hicolor and unthemed fallbacks, and where the user's theme is read.
   --
   --  @return Test suite for Guikit.Icon_Themes.
   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Guikit_Suite.Icon_Themes;
