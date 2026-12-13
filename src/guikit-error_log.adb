with Ada.Calendar.Formatting;
with Ada.Calendar.Time_Zones;
with Ada.Directories;
with Ada.Strings.Unbounded;
with Ada.Text_IO;

package body Guikit.Error_Log is

   use Ada.Strings.Unbounded;
   use type Ada.Directories.File_Size;

   --  The file names, and a gate the writers pass one at a time. File work
   --  is potentially blocking, so it is done outside the protected object,
   --  between Seize and Release.
   protected Gate is
      entry Seize;
      procedure Release;
      procedure Set (Current, Previous : String; Most : Positive);
      function Current return String;
      function Previous return String;
      function Most return Positive;
   private
      Busy      : Boolean := False;
      Log_Name  : Unbounded_String;
      Old_Name  : Unbounded_String;
      Log_Limit : Positive := Default_Limit;
   end Gate;

   protected body Gate is
      entry Seize when not Busy is
      begin
         Busy := True;
      end Seize;

      procedure Release is
      begin
         Busy := False;
      end Release;

      procedure Set (Current, Previous : String; Most : Positive) is
      begin
         Log_Name  := To_Unbounded_String (Current);
         Old_Name  := To_Unbounded_String (Previous);
         Log_Limit := Most;
      end Set;

      function Current return String is (To_String (Log_Name));
      function Previous return String is (To_String (Old_Name));
      function Most return Positive is (Log_Limit);
   end Gate;

   procedure Open (Folder : String; Application : String; Limit : Positive := Default_Limit) is
   begin
      if Folder = "" or else Application = "" then
         Gate.Set ("", "", Limit);
         return;
      end if;
      declare
         Own : constant String := Ada.Directories.Compose (Folder, Application);
      begin
         Gate.Set
           (Ada.Directories.Compose (Own, Application, "log"),
            Ada.Directories.Compose (Own, Application & ".old", "log"),
            Limit);
      end;
   exception
      --  A name the host will not compose: no log, rather than a failure.
      when others =>
         Gate.Set ("", "", Limit);
   end Open;

   function Path return String is (Gate.Current);

   --  The local date and time, to the second: 2026-12-13 14:05:09.
   function Stamp return String is
      Now : constant Ada.Calendar.Time := Ada.Calendar.Clock;
   begin
      return Ada.Calendar.Formatting.Image (Now, Time_Zone => Ada.Calendar.Time_Zones.UTC_Time_Offset (Now));
   exception
      --  A host that will not say its time zone: UTC, and said to be.
      when others =>
         return Ada.Calendar.Formatting.Image (Now) & " UTC";
   end Stamp;

   --  Append Line to the log, first moving a log past its limit aside.
   procedure Append (Line : String) is
      Name : constant String := Gate.Current;
      Old  : constant String := Gate.Previous;
      File : Ada.Text_IO.File_Type;
   begin
      Ada.Directories.Create_Path (Ada.Directories.Containing_Directory (Name));
      if Ada.Directories.Exists (Name) then
         if Ada.Directories.Size (Name) > Ada.Directories.File_Size (Gate.Most) then
            if Ada.Directories.Exists (Old) then
               Ada.Directories.Delete_File (Old);
            end if;
            Ada.Directories.Rename (Name, Old);
            Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Name);
         else
            Ada.Text_IO.Open (File, Ada.Text_IO.Append_File, Name);
         end if;
      else
         Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Name);
      end if;
      Ada.Text_IO.Put_Line (File, Line);
      Ada.Text_IO.Close (File);
   exception
      when others =>
         if Ada.Text_IO.Is_Open (File) then
            Ada.Text_IO.Close (File);
         end if;
         raise;
   end Append;

   procedure Write (Message : String) is
   begin
      if Gate.Current = "" then
         return;
      end if;
      Gate.Seize;
      begin
         Append (Stamp & "  " & Message);
      exception
         --  A log that cannot be written is no new failure.
         when others =>
            null;
      end;
      Gate.Release;
   exception
      --  Nothing to write to and nowhere to say so: the caller carries on.
      when others =>
         null;
   end Write;

   procedure Write_Exception (Occurrence : Ada.Exceptions.Exception_Occurrence; Context : String) is
   begin
      Write (Context & ": " & Ada.Exceptions.Exception_Information (Occurrence));
   exception
      --  As Write: a log that cannot be written is no new failure.
      when others =>
         null;
   end Write_Exception;

end Guikit.Error_Log;
