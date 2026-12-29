with AUnit.Test_Suites;

package Guikit_Suite.Device_Memory is
   --  Regression tests for device memory.

   --  Tests for Guikit.Device_Memory: blocks are reserved within the limit
   --  and the block count, recorded and given back.
   --
   --  @return Test suite for Guikit.Device_Memory.
   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Guikit_Suite.Device_Memory;
