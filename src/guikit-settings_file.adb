with Ada.Directories;
with Ada.Strings.Unbounded;
with GNAT.OS_Lib;
with Hostkit.Locks;

with Hostkit.Fs;

package body Guikit.Settings_File is

   use Ada.Strings.Unbounded;

   function Folder (App : String) return String is
      Config : constant String := Hostkit.Fs.Config_Directory;
   begin
      return (if Config = "" then "" else Hostkit.Fs.Join (Config, App));
   end Folder;

   function Path (App : String) return String is
      Dir : constant String := Folder (App);
   begin
      return (if Dir = "" then "" else Hostkit.Fs.Join (Dir, "settings"));
   end Path;

   function Parse (Text : String) return Value_Maps.Map is
      Result : Value_Maps.Map;
      First  : Natural := Text'First;
   begin
      while First <= Text'Last loop
         declare
            Last : Natural := First;
         begin
            while Last <= Text'Last and then Text (Last) not in ASCII.LF | ASCII.CR loop
               Last := Last + 1;
            end loop;
            declare
               Line : constant String := Text (First .. Last - 1);
            begin
               for Eq in Line'Range loop
                  if Line (Eq) = '=' then
                     if Eq > Line'First then
                        Result.Include (Line (Line'First .. Eq - 1), Line (Eq + 1 .. Line'Last));
                     end if;
                     exit;
                  end if;
               end loop;
            end;
            First := Last + 1;
         end;
      end loop;
      return Result;
   end Parse;

   procedure Validate (Key, Value : String) is
   begin
      if Key = "" or else (for some C of Key => C in '=' | ASCII.CR | ASCII.LF)
        or else (for some C of Value => C in ASCII.CR | ASCII.LF)
      then
         raise Constraint_Error with "settings require a nonempty key without '=' and single-line data";
      end if;
   end Validate;

   function Serialize (Values : Value_Maps.Map) return String is
      Text : Unbounded_String;
   begin
      for C in Values.Iterate loop
         Validate (Value_Maps.Key (C), Value_Maps.Element (C));
         Append (Text, Value_Maps.Key (C) & "=" & Value_Maps.Element (C) & ASCII.LF);
      end loop;
      return To_String (Text);
   end Serialize;

   procedure Read_Settings (Dir : String; Values : out Value_Maps.Map; Ok : out Boolean) is
      Text : Unbounded_String;
      Outcome : Hostkit.Fs.Read_Beneath_Outcome;
   begin
      Values.Clear;
      Hostkit.Fs.Read_Beneath (Dir, "settings", Natural'Last, Text, Outcome);
      case Outcome is
         when Hostkit.Fs.Read_Done =>
            Values := Parse (To_String (Text));
            Ok := True;
         when Hostkit.Fs.Read_Missing => Ok := True;
         when others => Ok := False;
      end case;
   end Read_Settings;

   function Load (App : String) return Value_Maps.Map is
      Dir : constant String := Folder (App);
      Values : Value_Maps.Map;
      Ok : Boolean;
   begin
      if Dir /= "" then
         Read_Settings (Dir, Values, Ok);
      end if;
      return Values;
   end Load;

   function Value (App : String; Key : String) return String is
      Values : constant Value_Maps.Map := Load (App);
   begin
      return (if Values.Contains (Key) then Values.Element (Key) else "");
   end Value;

   --  Only rename a complete, successfully closed file. Exclusive creation
   --  leaves any temporary file from an interrupted writer alone.
   procedure Replace (Target, Content : String) is
      use GNAT.OS_Lib;
      Base : constant String := Target & ".tmp." & Pid_To_Integer (Current_Process_Id)'Image;
      FD : File_Descriptor;
      Written : Integer;
      Closed, Deleted : Boolean;
   begin
      for Attempt in 1 .. 100 loop
         declare
            Temp : constant String := Base & "." & Attempt'Image;
         begin
            FD := Create_New_File (Temp, Binary);
            if FD /= Invalid_FD then
               Written := Write (FD, Content'Address, Content'Length);
               Close (FD, Closed);
               if not Closed or else Written /= Content'Length
                 or else not Hostkit.Fs.Replace_File (Temp, Target)
               then
                  Delete_File (Temp, Deleted);
               end if;
               return;
            end if;
         end;
      end loop;
   end Replace;

   procedure Set (App : String; Key : String; Value : String) is
      use Hostkit.Locks;
      Dir : constant String := Folder (App);
      Guard : Lock;
      Values : Value_Maps.Map;
      Ok : Boolean;
   begin
      Validate (Key, Value);
      if Dir = "" then
         return;
      end if;
      declare
         Target : constant String := Hostkit.Fs.Join (Dir, "settings");
      begin
         begin
            Ada.Directories.Create_Path (Dir);
         exception
            when Ada.Directories.Use_Error =>
               --  Another writer may have created the directory concurrently.
               if not Ada.Directories.Exists (Dir)
                 or else Ada.Directories.Kind (Dir) not in Ada.Directories.Directory
               then
                  raise;
               end if;
         end;
         --  The sibling lock survives replacement of the settings inode.
         if Acquire (Target & ".lock", Lock_Exclusive, Wait => True, Item => Guard) /= Lock_Ok then
            return;
         end if;
         Read_Settings (Dir, Values, Ok);
         if Ok then
            Values.Include (Key, Value);
            Replace (Target, Serialize (Values));
         end if;
         Release (Guard);
      exception
         when others =>
            Release (Guard);
            raise;
      end;
   exception
      when Ada.Directories.Use_Error | Ada.Directories.Name_Error =>
         null;  --  An unwritable configuration directory leaves settings unchanged.
   end Set;

end Guikit.Settings_File;
