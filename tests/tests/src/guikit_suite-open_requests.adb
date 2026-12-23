with AUnit;
with AUnit.Assertions;
with AUnit.Test_Cases;

with Ada.Strings.Unbounded;
with Ada.Strings.UTF_Encoding.Wide_Wide_Strings;

with Glfw.Open_Requests;
with Guikit_Tests_Config;

package body Guikit_Suite.Open_Requests is

   use AUnit.Assertions;
   package Requests renames Glfw.Open_Requests;
   use type Requests.Path_Vectors.Vector;

   type Open_Requests_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : Open_Requests_Test_Case) return AUnit.Message_String;
   overriding procedure Register_Tests (T : in out Open_Requests_Test_Case);

   procedure Test_Queue (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Host (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding function Name (T : Open_Requests_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("guikit open requests");
   end Name;

   overriding procedure Register_Tests (T : in out Open_Requests_Test_Case) is
   begin
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Queue'Access, "requests wait in order, up to the limit taken and the most kept");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Host'Access, "macOS delivers file URLs through GLFW's delegate; other hosts have no handler");
   end Register_Tests;

   --  The paths, each in brackets, for a failure message.
   function Paths (Items : Requests.Path_Vectors.Vector) return String is
      Result : Ada.Strings.Unbounded.Unbounded_String;
   begin
      for Item of Items loop
         Ada.Strings.Unbounded.Append (Result, "[" & Item & "]");
      end loop;
      return (if Items.Is_Empty then "none" else Ada.Strings.Unbounded.To_String (Result));
   end Paths;

   procedure Test_Queue (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Taken : Requests.Path_Vectors.Vector := Requests.Take;
   begin
      Requests.Add ("/books/one.epub");
      Requests.Add ("");
      Requests.Add ("/books/two.epub");
      Requests.Add ("/books/three.epub");
      Taken := Requests.Take (Limit => 2);
      Assert (Natural (Taken.Length) = 2 and then Taken (1) = "/books/one.epub" and then Taken (2) = "/books/two.epub",
              "the oldest two, the empty path left out: " & Paths (Taken));
      Taken := Requests.Take;
      Assert (Natural (Taken.Length) = 1 and then Taken (1) = "/books/three.epub", "the rest on the next take");
      Assert (Requests.Take.Is_Empty, "nothing left");
      for I in 1 .. Requests.Max_Pending + 5 loop
         Requests.Add ("/books/" & I'Image & ".epub");
      end loop;
      Taken := Requests.Take (Limit => Requests.Max_Pending + 10);
      Assert (Natural (Taken.Length) = Requests.Max_Pending
              and then Taken (Requests.Max_Pending) = "/books/" & Requests.Max_Pending'Image & ".epub",
              "the first Max_Pending kept, the rest dropped");
   end Test_Queue;

   --  Text's bytes in hexadecimal, to tell spellings that print alike apart.
   function Bytes (Text : String) return String;
   function Bytes (Text : String) return String is
      Digits_Of : constant String := "0123456789ABCDEF";
      Result : Ada.Strings.Unbounded.Unbounded_String;
   begin
      for C of Text loop
         Ada.Strings.Unbounded.Append
           (Result, " " & Digits_Of (Character'Pos (C) / 16 + 1) & Digits_Of (Character'Pos (C) mod 16 + 1));
      end loop;
      return Ada.Strings.Unbounded.To_String (Result);
   end Bytes;

   procedure Test_Host (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Accented : constant String :=
        "/tmp/" & Ada.Strings.UTF_Encoding.Wide_Wide_Strings.Encode ("caf" & Wide_Wide_Character'Val (16#E9#))
        & " book.epub";
      Sent : Requests.Path_Vectors.Vector;
      Discard : constant Requests.Path_Vectors.Vector := Requests.Take;
      pragma Unreferenced (Discard);
   begin
      Sent.Append (Accented);
      Sent.Append ("/tmp/second.epub");
      --  The host decides which branch runs; on each the other is dead code.
      pragma Warnings (Off, "condition is always*");
      if Guikit_Tests_Config.Alire_Host_OS = "macos" then
         Assert (Requests.Install, "the handler is added to GLFWApplicationDelegate");
         Assert (Requests.Install, "installing again is harmless");
         Assert (Requests.Send_Through_Host (Sent), "the open-URLs message is sent");
         declare
            --  Taken once: the message would otherwise empty the queue
            --  before the comparison, in whichever order they are evaluated.
            Arrived : constant Requests.Path_Vectors.Vector := Requests.Take;
            --  A file URL's path comes back decomposed, as macOS spells file
            --  names; APFS takes either spelling for the same file.
            Decomposed : constant String :=
              "/tmp/" & Ada.Strings.UTF_Encoding.Wide_Wide_Strings.Encode
                ("cafe" & Wide_Wide_Character'Val (16#301#)) & " book.epub";
         begin
            Assert (Natural (Arrived.Length) = 2
                    and then (Arrived (1) = Accented or else Arrived (1) = Decomposed)
                    and then Arrived (2) = "/tmp/second.epub",
                    "the file URLs arrive as their paths, in order: " & Paths (Arrived)
                    & (if Arrived.Is_Empty then "" else " (first:" & Bytes (Arrived (1)) & ")"));
         end;
      else
         Assert (not Requests.Install, "this host passes files to open on the command line");
         Assert (not Requests.Send_Through_Host (Sent), "nothing to send to");
         Assert (Requests.Take.Is_Empty, "nothing arrives");
      end if;
      pragma Warnings (On, "condition is always*");
   end Test_Host;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Open_Requests_Test_Case));
      return Result;
   end Suite;

end Guikit_Suite.Open_Requests;
