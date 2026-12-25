with AUnit;
with AUnit.Assertions;
with AUnit.Test_Cases;

with Interfaces;
with System;
with System.Storage_Elements;

with Guikit.Device_Memory;

package body Guikit_Suite.Device_Memory is

   use AUnit.Assertions;
   package Memory renames Guikit.Device_Memory;
   use type Interfaces.Unsigned_64;

   type Device_Memory_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : Device_Memory_Test_Case) return AUnit.Message_String;
   overriding procedure Register_Tests (T : in out Device_Memory_Test_Case);

   procedure Test_Limit (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Blocks (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Driver (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding function Name (T : Device_Memory_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("guikit device memory");
   end Name;

   overriding procedure Register_Tests (T : in out Device_Memory_Test_Case) is
   begin
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Limit'Access, "blocks are reserved within the limit, recorded and given back");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Blocks'Access, "no more than Max_Blocks are held at once");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Driver'Access, "what the driver holds and reports counts against the limit");
   end Register_Tests;

   --  A handle no driver gave out, for block N.
   function Handle (N : Positive) return System.Address is
     (System.Storage_Elements.To_Address (System.Storage_Elements.Integer_Address (N * 16)));

   procedure Test_Limit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Start : constant Memory.Amount := Memory.Used;
      Count : constant Natural := Memory.Blocks;
   begin
      Assert (Memory.Limit = Memory.Unbounded, "there is no limit until one is set");
      Memory.Set_Limit (Start + 1_000);

      Assert (not Memory.Reserve (1_001), "a block past the limit is refused");
      Assert (Memory.Used = Start and then Memory.Blocks = Count, "a refused block sets nothing aside");

      Assert (Memory.Reserve (600), "a block within the limit is set aside");
      Assert (Memory.Used = Start + 600 and then Memory.Blocks = Count + 1, "its bytes and itself are counted");
      Memory.Record_Block (Handle (1), 600);
      Assert (Memory.Used = Start + 600, "recording the block keeps its bytes counted");

      Assert (not Memory.Reserve (401), "what is left of the limit is all there is");
      Assert (Memory.Reserve (400), "up to the limit exactly");
      Memory.Cancel (400);
      Assert (Memory.Used = Start + 600 and then Memory.Blocks = Count + 1, "a cancelled reservation is given back");

      Assert (Memory.Reserve (400), "the room is there again");
      Memory.Record_Block (System.Null_Address, 400);
      Assert (Memory.Used = Start + 600 and then Memory.Blocks = Count + 1,
              "a null block gives its reservation back");

      Memory.Release (Handle (2));
      Memory.Release (System.Null_Address);
      Assert (Memory.Used = Start + 600, "a handle never recorded gives back nothing");

      Memory.Set_Limit (Start + 100);
      Assert (not Memory.Reserve (1), "a limit lowered below what is held refuses even a byte");
      Memory.Set_Limit (Start + 1_000);

      Memory.Release (Handle (1));
      Assert (Memory.Used = Start and then Memory.Blocks = Count, "releasing the block gives back its bytes");
      Memory.Release (Handle (1));
      Assert (Memory.Used = Start and then Memory.Blocks = Count, "releasing it twice gives back nothing more");

      Memory.Set_Limit (Start + 100);
      Assert (Memory.Reserve (100) and then not Memory.Reserve (1), "a new limit counts what is held");
      Memory.Cancel (100);
      Memory.Set_Limit (Memory.Unbounded);
      Assert (Memory.Reserve (Memory.Amount'Last - Memory.Used), "no limit leaves the whole range");
      Assert (not Memory.Reserve (1), "the count never wraps around");
      Memory.Cancel (Memory.Amount'Last - Start);
      Assert (Memory.Used = Start, "the large reservation is given back");
   end Test_Limit;

   procedure Test_Blocks (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Start : constant Memory.Amount := Memory.Used;
      Taken : Natural := 0;
   begin
      Memory.Set_Limit (Memory.Unbounded);
      while Memory.Blocks < Memory.Max_Blocks loop
         Assert (Memory.Reserve (1), "a block is set aside while the count allows");
         Taken := Taken + 1;
         Memory.Record_Block (Handle (Taken), 1);
      end loop;
      Assert (not Memory.Reserve (1), "a block past Max_Blocks is refused");
      Memory.Hold (Handle (Taken + 1), 5);
      Assert (Memory.Blocks = Memory.Max_Blocks and then Memory.Used = Start + Memory.Amount (Taken),
              "nor is one the driver gave counted past them");
      Memory.Release (Handle (Taken));
      Assert (Memory.Reserve (1), "releasing one makes room for another");
      Memory.Record_Block (Handle (Taken), 1);
      for N in 1 .. Taken loop
         Memory.Release (Handle (N));
      end loop;
      Assert (Memory.Used = Start and then Memory.Blocks = Memory.Max_Blocks - Taken, "every block is given back");
   end Test_Blocks;

   procedure Test_Driver (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Start : constant Memory.Amount := Memory.Used;
      Count : constant Natural := Memory.Blocks;
   begin
      Memory.Set_Limit (Start + 1_000);
      Memory.Hold (Handle (1), 1_500);
      Assert (Memory.Used = Start + 1_500 and then Memory.Blocks = Count + 1,
              "what the driver gave is held past the limit");
      Assert (not Memory.Reserve (1), "and leaves the next reservation no room");
      Memory.Hold (System.Null_Address, 10);
      Assert (Memory.Used = Start + 1_500, "a null handle holds nothing");
      Memory.Release (Handle (1));
      Assert (Memory.Used = Start and then Memory.Blocks = Count, "released, it is given back");

      Assert (Memory.Driver_Extra = 0, "nothing extra until the driver reports");
      Memory.Note_Usage (Start + 700);
      Assert (Memory.Driver_Extra = 700, "what the driver reports past the count is extra");
      Assert (not Memory.Reserve (301) and then Memory.Reserve (300), "the extra counts against the limit");
      Memory.Cancel (300);
      Assert (Memory.Driver_Extra = 700, "a cancelled block leaves the report as it was");
      Memory.Note_Usage (Start + 1_200);
      Assert (not Memory.Reserve (1), "a report past the limit leaves no room");
      Memory.Note_Usage (Start);
      Assert (Memory.Driver_Extra = 0, "a report of no more than the count is no extra");
      Assert (Memory.Reserve (1_000), "and the whole limit is there again");
      Memory.Cancel (1_000);
      Memory.Note_Usage (0);
      Memory.Set_Limit (Memory.Unbounded);
   end Test_Driver;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Device_Memory_Test_Case));
      return Result;
   end Suite;

end Guikit_Suite.Device_Memory;
