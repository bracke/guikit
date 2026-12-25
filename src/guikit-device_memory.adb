package body Guikit.Device_Memory is

   use type Interfaces.Unsigned_64;
   use type System.Address;

   type Block is record
      Handle : System.Address := System.Null_Address;
      Bytes  : Amount := 0;
   end record;

   type Block_Array is array (1 .. Max_Blocks) of Block;

   protected Counter is
      procedure Set_Limit (Bytes : Amount);
      function Limit return Amount;
      function Used return Amount;
      function Driver_Extra return Amount;
      procedure Note_Usage (Bytes : Amount);
      function Blocks return Natural;
      procedure Hold (Handle : System.Address; Bytes : Amount);
      procedure Reserve (Bytes : Amount; Done : out Boolean);
      procedure Cancel (Bytes : Amount);
      procedure Record_Block (Handle : System.Address; Bytes : Amount);
      procedure Release (Handle : System.Address);
   private
      Ceiling  : Amount := Unbounded;
      Held     : Amount := 0;
      Extra    : Amount := 0;
      Count    : Natural := 0;
      Recorded : Block_Array;
   end Counter;

   protected body Counter is

      procedure Set_Limit (Bytes : Amount) is
      begin
         Ceiling := Bytes;
      end Set_Limit;

      function Limit return Amount is (Ceiling);

      function Used return Amount is (Held);

      function Driver_Extra return Amount is (Extra);

      procedure Note_Usage (Bytes : Amount) is
      begin
         Extra := (if Bytes > Held then Bytes - Held else 0);
      end Note_Usage;

      function Blocks return Natural is (Count);

      procedure Reserve (Bytes : Amount; Done : out Boolean) is
      begin
         Done := Count < Max_Blocks and then Held <= Ceiling and then Extra <= Ceiling - Held
           and then Bytes <= Ceiling - Held - Extra;
         if Done then
            Held := Held + Bytes;
            Count := Count + 1;
         end if;
      end Reserve;

      procedure Cancel (Bytes : Amount) is
      begin
         Held := (if Bytes <= Held then Held - Bytes else 0);
         Count := (if Count > 0 then Count - 1 else 0);
      end Cancel;

      procedure Record_Block (Handle : System.Address; Bytes : Amount) is
      begin
         if Handle = System.Null_Address then
            Cancel (Bytes);
            return;
         end if;
         for Slot of Recorded loop
            if Slot.Handle = System.Null_Address then
               Slot := (Handle => Handle, Bytes => Bytes);
               return;
            end if;
         end loop;
      end Record_Block;

      procedure Hold (Handle : System.Address; Bytes : Amount) is
      begin
         if Count = Max_Blocks then
            return;
         end if;
         --  A null handle is given straight back by Record_Block.
         Held := (if Bytes <= Amount'Last - Held then Held + Bytes else Amount'Last);
         Count := Count + 1;
         Record_Block (Handle, Bytes);
      end Hold;

      procedure Release (Handle : System.Address) is
      begin
         if Handle = System.Null_Address then
            return;
         end if;
         for Slot of Recorded loop
            if Slot.Handle = Handle then
               Cancel (Slot.Bytes);
               Slot := (others => <>);
               return;
            end if;
         end loop;
      end Release;

   end Counter;

   procedure Set_Limit (Bytes : Amount) is
   begin
      Counter.Set_Limit (Bytes);
   end Set_Limit;

   function Limit return Amount is (Counter.Limit);

   function Used return Amount is (Counter.Used);

   function Blocks return Natural is (Counter.Blocks);

   function Driver_Extra return Amount is (Counter.Driver_Extra);

   procedure Note_Usage (Bytes : Amount) is
   begin
      Counter.Note_Usage (Bytes);
   end Note_Usage;

   procedure Hold (Handle : System.Address; Bytes : Amount) is
   begin
      Counter.Hold (Handle, Bytes);
   end Hold;

   function Reserve (Bytes : Amount) return Boolean is
      Done : Boolean;
   begin
      Counter.Reserve (Bytes, Done);
      return Done;
   end Reserve;

   procedure Cancel (Bytes : Amount) is
   begin
      Counter.Cancel (Bytes);
   end Cancel;

   procedure Record_Block (Handle : System.Address; Bytes : Amount) is
   begin
      Counter.Record_Block (Handle, Bytes);
   end Record_Block;

   procedure Release (Handle : System.Address) is
   begin
      Counter.Release (Handle);
   end Release;

end Guikit.Device_Memory;
