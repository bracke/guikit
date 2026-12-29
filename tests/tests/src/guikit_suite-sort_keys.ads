with AUnit.Test_Suites;

package Guikit_Suite.Sort_Keys is
   --  Regression tests for sort keys.

   --  Tests for Guikit.Sort_Keys: names sort by their base letters whatever
   --  their case and accents, and however the accents are stored.
   --
   --  @return Test suite for Guikit.Sort_Keys.
   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Guikit_Suite.Sort_Keys;
