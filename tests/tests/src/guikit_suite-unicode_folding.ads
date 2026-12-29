with AUnit.Test_Suites;

package Guikit_Suite.Unicode_Folding is
   --  Regression tests for unicode folding.

   --  Tests for Guikit.Unicode_Folding: every script folds, Compose is
   --  applied, and stray bytes are kept.
   --
   --  @return Test suite for Guikit.Unicode_Folding.
   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Guikit_Suite.Unicode_Folding;
