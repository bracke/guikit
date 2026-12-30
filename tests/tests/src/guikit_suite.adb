with Guikit_Suite.Images;
with Guikit_Suite.Widgets;
with Guikit_Suite.Layout;
with Guikit_Suite.Utf8;
with Guikit_Suite.Input;
with Guikit_Suite.Frame_Analysis;
with Guikit_Suite.Palette;
with Guikit_Suite.Command_Palette;
with Guikit_Suite.Row_Form;
with Guikit_Suite.Regexp_Helper;
with Guikit_Suite.Settings_Panel;
with Guikit_Suite.File_Icons;
with Guikit_Suite.Segmented;
with Guikit_Suite.Toggle_List;
with Guikit_Suite.Dropdown;
with Guikit_Suite.Item_Grid;
with Guikit_Suite.Tree_Panel;
with Guikit_Suite.Text;
with Guikit_Suite.Bidi;
with Guikit_Suite.Icon_Themes;
with Guikit_Suite.Display_Scale;
with Guikit_Suite.Unicode_Folding;
with Guikit_Suite.Error_Log;
with Guikit_Suite.Localization;
with Guikit_Suite.Display_Text;
with Guikit_Suite.Device_Memory;
with Guikit_Suite.Open_Requests;
with Guikit_Suite.Sort_Keys;
with Guikit_Suite.Accessibility;

package body Guikit_Suite is

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (Guikit_Suite.Widgets.Suite);
      Result.Add_Test (Guikit_Suite.Images.Suite);
      Result.Add_Test (Guikit_Suite.Layout.Suite);
      Result.Add_Test (Guikit_Suite.Utf8.Suite);
      Result.Add_Test (Guikit_Suite.Input.Suite);
      Result.Add_Test (Guikit_Suite.Frame_Analysis.Suite);
      Result.Add_Test (Guikit_Suite.Palette.Suite);
      Result.Add_Test (Guikit_Suite.Command_Palette.Suite);
      Result.Add_Test (Guikit_Suite.Row_Form.Suite);
      Result.Add_Test (Guikit_Suite.Regexp_Helper.Suite);
      Result.Add_Test (Guikit_Suite.Settings_Panel.Suite);
      Result.Add_Test (Guikit_Suite.File_Icons.Suite);
      Result.Add_Test (Guikit_Suite.Segmented.Suite);
      Result.Add_Test (Guikit_Suite.Toggle_List.Suite);
      Result.Add_Test (Guikit_Suite.Dropdown.Suite);
      Result.Add_Test (Guikit_Suite.Item_Grid.Suite);
      Result.Add_Test (Guikit_Suite.Tree_Panel.Suite);
      Result.Add_Test (Guikit_Suite.Text.Suite);
      Result.Add_Test (Guikit_Suite.Bidi.Suite);
      Result.Add_Test (Guikit_Suite.Icon_Themes.Suite);
      Result.Add_Test (Guikit_Suite.Unicode_Folding.Suite);
      Result.Add_Test (Guikit_Suite.Display_Scale.Suite);
      Result.Add_Test (Guikit_Suite.Error_Log.Suite);
      Result.Add_Test (Guikit_Suite.Localization.Suite);
      Result.Add_Test (Guikit_Suite.Display_Text.Suite);
      Result.Add_Test (Guikit_Suite.Open_Requests.Suite);
      Result.Add_Test (Guikit_Suite.Device_Memory.Suite);
      Result.Add_Test (Guikit_Suite.Sort_Keys.Suite);
      Result.Add_Test (Guikit_Suite.Accessibility.Suite);
      return Result;
   end Suite;

end Guikit_Suite;
