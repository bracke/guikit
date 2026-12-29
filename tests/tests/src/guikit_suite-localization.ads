with AUnit.Test_Suites;

package Guikit_Suite.Localization is
   --  Regression tests for localization.

   --  Tests for Guikit.Locales and Guikit.Localization: locale names
   --  normalized and spelled back, the process's locales read from the
   --  environment, and catalogue texts falling back from region to language
   --  to English, with arguments, verbatim names and plurals.
   --
   --  @return Test suite for Guikit.Locales and Guikit.Localization.
   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Guikit_Suite.Localization;
