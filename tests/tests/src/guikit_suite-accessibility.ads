with AUnit.Test_Suites;

package Guikit_Suite.Accessibility is
   --  Regression tests for accessibility.

   --  Tests for Guikit.Accessibility and its session: roles and states as a
   --  screen reader hears them, frame nodes nested by geometry, windows
   --  combined into one application tree and requests routed back to their
   --  window, and the session's publication policy.
   --
   --  @return Test suite for Guikit.Accessibility.
   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Guikit_Suite.Accessibility;
