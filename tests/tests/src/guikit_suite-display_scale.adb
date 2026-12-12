with AUnit;
with AUnit.Assertions;
with AUnit.Test_Cases;

with Guikit.Display_Scale;

package body Guikit_Suite.Display_Scale is

   use AUnit.Assertions;

   package DS renames Guikit.Display_Scale;

   type Scale_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : Scale_Test_Case) return AUnit.Message_String;
   overriding procedure Register_Tests (T : in out Scale_Test_Case);

   procedure Test_Scale (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding function Name (T : Scale_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("guikit display scale");
   end Name;

   overriding procedure Register_Tests (T : in out Scale_Test_Case) is
   begin
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Scale'Access, "the framebuffer's ratio or else the content scale, clamped to 1 .. 8");
   end Register_Tests;

   procedure Test_Scale (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (DS.Pixel_Ratio (1600, 800, 1.0) = 2.0, "a 2x framebuffer");
      Assert (DS.Pixel_Ratio (0, 800, 1.5) = 1.5, "an unknown size keeps the ratio in use");
      Assert (DS.Display_Scale (1600, 800, 2.0, 1.0) = 2.0, "a 2x framebuffer is not scaled again by content scale");
      Assert (DS.Display_Scale (800, 800, 1.5, 1.0) = 1.5, "a same-size framebuffer at 150% draws at 1.5");
      Assert (DS.Display_Scale (800, 800, 0.5, 1.0) = 1.0, "never below 1");
      Assert (DS.Display_Scale (800, 800, 12.0, 1.0) = 8.0, "never above 8");
      Assert (DS.Display_Scale (0, 800, 1.5, 1.25) = 1.25, "an unknown framebuffer keeps the scale in use");
      Assert (DS.Scaled (26, 1.5) = 39, "a size at 150%");
      Assert (DS.Scaled (1, 0.1) = 1, "never below one pixel");
   end Test_Scale;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Scale_Test_Case));
      return Result;
   end Suite;

end Guikit_Suite.Display_Scale;
