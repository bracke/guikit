with Ada.Directories;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Ada.Text_IO;

with AUnit;
with AUnit.Assertions;
with AUnit.Test_Cases;

with Guikit.Error_Log;

package body Guikit_Suite.Error_Log is

   use AUnit.Assertions;
   use Ada.Strings.Unbounded;
   use type Ada.Directories.File_Size;

   type Log_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : Log_Test_Case) return AUnit.Message_String;
   overriding procedure Register_Tests (T : in out Log_Test_Case);

   procedure Test_Write (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Limit (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Off (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding function Name (T : Log_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("guikit error log");
   end Name;

   overriding procedure Register_Tests (T : in out Log_Test_Case) is
   begin
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Write'Access, "lines and exceptions are appended to Folder/App/App.log, made on the first write");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Limit'Access, "a log past its limit is moved aside to App.old.log");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Off'Access, "an empty folder turns logging off");
   end Register_Tests;

   --  A fresh folder for one test.
   function Scratch (Leaf : String) return String is
      Folder : constant String := Ada.Directories.Compose (Ada.Directories.Current_Directory, Leaf);
   begin
      if Ada.Directories.Exists (Folder) then
         Ada.Directories.Delete_Tree (Folder);
      end if;
      return Folder;
   end Scratch;

   function Contents (Path : String) return String is
      File   : Ada.Text_IO.File_Type;
      Result : Unbounded_String;
   begin
      Ada.Text_IO.Open (File, Ada.Text_IO.In_File, Path);
      while not Ada.Text_IO.End_Of_File (File) loop
         Append (Result, Ada.Text_IO.Get_Line (File) & ASCII.LF);
      end loop;
      Ada.Text_IO.Close (File);
      return To_String (Result);
   end Contents;

   function Has (Text, Part : String) return Boolean is (Ada.Strings.Fixed.Index (Text, Part) > 0);

   procedure Test_Write (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Folder : constant String := Scratch ("error-log-write");
      Log    : constant String :=
        Ada.Directories.Compose (Ada.Directories.Compose (Folder, "demo"), "demo", "log");
   begin
      Guikit.Error_Log.Open (Folder, "demo");
      Assert (Guikit.Error_Log.Path = Log, "the log is Folder/demo/demo.log, got " & Guikit.Error_Log.Path);
      Assert (not Ada.Directories.Exists (Folder), "nothing is made before something is written");
      Guikit.Error_Log.Write ("first problem");
      Guikit.Error_Log.Write ("second problem");
      begin
         raise Program_Error with "deliberate";
      exception
         when Error : Program_Error =>
            Guikit.Error_Log.Write_Exception (Error, "while testing");
      end;
      declare
         Text : constant String := Contents (Log);
      begin
         Assert (Has (Text, "  first problem"), "the first line is there: " & Text);
         Assert (Has (Text, "  second problem"), "the second line is appended");
         Assert (Ada.Strings.Fixed.Index (Text, "first") < Ada.Strings.Fixed.Index (Text, "second"), "in order");
         Assert (Has (Text, "while testing: ") and then Has (Text, "PROGRAM_ERROR") and then Has (Text, "deliberate"),
                 "an exception is written with its context, name and message: " & Text);
         Assert (Text (Text'First) in '0' .. '9', "each line starts with its date");
      end;
      Guikit.Error_Log.Open ("", "");
      Ada.Directories.Delete_Tree (Folder);
   end Test_Write;

   procedure Test_Limit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Folder : constant String := Scratch ("error-log-limit");
      Own    : constant String := Ada.Directories.Compose (Folder, "demo");
      Log    : constant String := Ada.Directories.Compose (Own, "demo", "log");
      Old    : constant String := Ada.Directories.Compose (Own, "demo.old", "log");
   begin
      Guikit.Error_Log.Open (Folder, "demo", Limit => 100);
      for I in 1 .. 4 loop
         Guikit.Error_Log.Write ("line" & I'Image & " " & (1 .. 30 => 'x'));
      end loop;
      Assert (Ada.Directories.Exists (Old), "the full log was moved aside");
      Assert (Has (Contents (Old), "line 1") and then not Has (Contents (Log), "line 1"),
              "the oldest line is in the old log only");
      Assert (Has (Contents (Log), "line 4"), "the newest line is in the log");
      for I in 5 .. 12 loop
         Guikit.Error_Log.Write ("line" & I'Image & " " & (1 .. 30 => 'x'));
      end loop;
      Assert (not Has (Contents (Old), "line 1 "), "a second move replaces the old log");
      Assert (Ada.Directories.Size (Log) < 300, "the log stays near its limit");
      Guikit.Error_Log.Open ("", "");
      Ada.Directories.Delete_Tree (Folder);
   end Test_Limit;

   procedure Test_Off (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Guikit.Error_Log.Open ("", "demo");
      Assert (Guikit.Error_Log.Path = "", "no folder, no log");
      Guikit.Error_Log.Write ("goes nowhere");
      Guikit.Error_Log.Open (Ada.Directories.Current_Directory, "");
      Assert (Guikit.Error_Log.Path = "", "no name, no log");
   end Test_Off;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Log_Test_Case));
      return Result;
   end Suite;

end Guikit_Suite.Error_Log;
