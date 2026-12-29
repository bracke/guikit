with AUnit.Test_Suites;

package Guikit_Suite.Display_Scale is
   --  Regression tests for display scale.

   --  Tests for Guikit.Display_Scale: the framebuffer ratio, the content
   --  scale, and sizes scaled by them.
   --
   --  @return Test suite for Guikit.Display_Scale.
   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Guikit_Suite.Display_Scale;
