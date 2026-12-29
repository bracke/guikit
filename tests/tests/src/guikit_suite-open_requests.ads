with AUnit.Test_Suites;

package Guikit_Suite.Open_Requests is
   --  Regression tests for open requests.

   --  Tests for Glfw.Open_Requests: the paths the desktop asks the app to
   --  open wait in order, within their bounds, and on macOS arrive through
   --  the handler on GLFW's application delegate.
   --
   --  @return Test suite for Glfw.Open_Requests.
   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Guikit_Suite.Open_Requests;
