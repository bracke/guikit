with AUnit.Test_Suites;

--  Tests of framebuffer image placement and lifetime.
package Guikit_Suite.Images is
   --  Return the image-quad regression suite.
   --
   --  @return Tests of clipping, reuse, removal and admission failure.
   function Suite return AUnit.Test_Suites.Access_Test_Suite;
end Guikit_Suite.Images;
