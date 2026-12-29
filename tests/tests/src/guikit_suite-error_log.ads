with AUnit.Test_Suites;

package Guikit_Suite.Error_Log is
   --  Regression tests for error log.

   --  Tests for Guikit.Error_Log: the log's place, lines appended, an
   --  exception written out, the size limit, and logging turned off.
   --
   --  @return Test suite for Guikit.Error_Log.
   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Guikit_Suite.Error_Log;
