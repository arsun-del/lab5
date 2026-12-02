/*
 * File: datapath.v
 * Created: 4/5/1998
 * Modules contained: datapath
 *
 * Changelog:
 * 23 Oct 2009: Separated paths.v into datapath.v and controlpath.v
 * 17 Nov 2009: Minor updates to facilitate synthesis (mcbender)
 * 13 Oct 2010: Updated always to always_comb and always_ff.Renamed to.sv(abeera)
 * 17 Oct 2010: Updated to use enums instead of define's (iclanton)
 * 24 Oct 2010: Updated to use stuct (abeera)
 * 9  Nov 2010: Slightly modified variable names (abeera)
 * 25 Apr 2013: Changed newMDR to tri (mromanko)
 * 8  Mar 2019: Changed to fit RISC240 spec (pbannai)
 * 4  Nov 2019: Changed MDR to fit Altera IP block (mgcai)
 */

`include "constants.sv"

/*
 * module datapath
 *
 * This is the datapath for the RISC240.  Modules are instantiated and
 * connected.
 */
module datapath (
   output [15:0] ir,
   output [3:0]  condCodes,
   output [15:0] aluSrcA,
   output [15:0] aluSrcB,
   output [127:0] viewReg, //register for viewing in debugging
   output [15:0] aluResult,
   output [15:0] pc,
   output [15:0] memAddr,
   output [15:0] MDRout,  // output of datapath just for viewing
   inout  [15:0] dataBus,
   output [2:0]  selRD,
   output [2:0]  selRS1,
   output [2:0]  selRS2,
   input logic [13:0] fromSwitches,
   output logic [13:0] toLEDs,
   input controlPts  cPts,
   input         clock,
   input         reset_L);

   logic [15:0] regRS1, regRS2;
   logic [15:0] memOut;
   logic [14:0] marOut;
   logic [3:0]  newCC;
   logic loadReg_L, loadPC_L, loadMDR_L, writeMD_L, loadMAR_L, loadIR_L;
   tri   [15:0] newMDR;
   logic hisel;

  logic is_mmio_write_addr;
  logic is_mmio_read_addr;

  logic read_from_switches;
  logic read_from_memory;
  logic write_to_LEDs;
  logic write_to_memory;


   // Assign wires
   assign loadMDR_L = writeMD_L & cPts.re_L;
   // build muxes on these select control points
   assign hisel = (cPts.alu_op == 4'b0110); // idk
   assign selRD  = (hisel)? ir[8:6]+1 : ir[8:6];
   assign selRS1 = (hisel)? ir[5:3]+1 : ir[5:3];
   assign selRS2 = (hisel)? ir[2:0]+1 : ir[2:0];

   assign memAddr = {marOut, 1'b0};

   // Instantiate the modules that we need:
   reg_file rfile(
           .outRS1(regRS1),
           .outRS2(regRS2),
           .outView(viewReg),
           .in(aluResult),
           .selRD,
           .selRS1,
           .selRS2,
           .clock,
           .reset_L,
           .load_L(loadReg_L));

   tridrive #(.WIDTH(16)) a(.data(aluResult), .bus(newMDR), .en_L(writeMD_L)),

                          b(
                            .data(dataBus), 
                            .bus(newMDR), 
                            .en_L(!read_from_memory)
                          ), // change here

                          c(
                            .data(MDRout), 
                            .bus(dataBus), 
                            .en_L(!write_to_memory)
                          ); 

  // comparators
  assign is_mmio_write_addr = (memAddr == 16'h0600);  // new variables
  assign is_mmio_read_addr = (memAddr == 16'h0610); 
  
  assign read_from_switches = (is_mmio_read_addr && !cPts.re_L);
  assign read_from_memory = (!is_mmio_read_addr && !cPts.re_L);

  assign write_to_LEDs = (is_mmio_write_addr && !cPts.we_L);
  assign write_to_memory = (!is_mmio_write_addr && !cPts.we_L && !is_mmio_read_addr);


  // tri state driver for writing


   tridrive #(.WIDTH(16)) from_device (
    .data({2'b0, fromSwitches}),
    .bus(newMDR),
    .en_L(!read_from_switches)
   );
/*
  // device switch register
   register #(.WIDTH(16)) devswReg(.out(device_reg_out), 
                                .in(fromSwitches), 
                                .load_L(!read_from_switches),
                                .clock(clock), .reset_L(reset_L));
*/   
  // device LED register
   register #(.WIDTH(14)) devldReg(.out(toLEDs), 
                                .in(MDRout[13:0]), 
                                .load_L(!write_to_LEDs),
                                .clock(clock), .reset_L(reset_L));


  
   aluMux #(.WIDTH(16)) MuxA(.inA(regRS1),
                             .inB(pc),
                             .inC(MDRout),
                             .out(aluSrcA),
                             .sel(cPts.srcA)),
                        MuxB(.inA(regRS2),
                             .inB(pc),
                             .inC(MDRout),
                             .out(aluSrcB),
                             .sel(cPts.srcB));

   alu alu_dp(.out(aluResult), .condCodes(newCC), .inA(aluSrcA), .inB(aluSrcB),
              .opcode(cPts.alu_op), .prev_carry(condCodes[2])); // addedd new prev_carry

   logic [7:0] dest_out;
   decoder #(8) reg_load_decoder(.I(cPts.dest),
                                 .en(1'b1),
                                 .D(dest_out));

   assign {loadIR_L, loadMAR_L, writeMD_L, loadPC_L, loadReg_L} = dest_out[4:0];

   register #(.WIDTH(16)) memDataReg(.out(MDRout), .in(newMDR), .load_L(loadMDR_L),
                                     .clock(clock), .reset_L(reset_L));
   register #(.WIDTH(16)) pcReg(     .out(pc), .in(aluResult), .load_L(loadPC_L),
                                     .clock(clock), .reset_L(reset_L));
   register #(.WIDTH(15)) memAddrReg(.out(marOut), .in(aluResult[15:1]), .load_L(loadMAR_L),
                                     .clock(clock), .reset_L(reset_L));

  


   register #(.WIDTH(16)) instrReg(  .out(ir), .in(aluResult), .load_L(loadIR_L),
                                     .clock(clock), .reset_L(reset_L));
   register #(.WIDTH(4)) condCodeReg(.out(condCodes), .in(newCC), .load_L(cPts.lcc_L),
                                     .clock(clock), .reset_L(reset_L));

endmodule
