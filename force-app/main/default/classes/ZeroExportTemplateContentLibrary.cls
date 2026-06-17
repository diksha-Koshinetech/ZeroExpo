public class ZeroExportTemplateContentLibrary {
  public static String getDemoDefaultTemplateJson() {
    Map<String, Object> template = new Map<String, Object>{
      'dataSource' => new Map<String, Object>{
        'primaryObject' => 'Account',
        'primaryTag' => 'Account',
        'primaryFields' => new List<Object>{ 'Name', 'Industry' },
        'relatedSources' => new List<Object>()
      },
      'nodes' => new List<Object>{
        new Map<String, Object>{
          'type' => 'section',
          'children' => new List<Object>{
            new Map<String, Object>{
              'type' => 'heading',
              'value' => 'ACCOUNT SUMMARY REPORT',
              'level' => 'H1',
              'style' => new Map<String, Object>{
                'text-align' => 'center',
                'margin-bottom' => '20px',
                'color' => '#1f2937'
              }
            },
            new Map<String, Object>{
              'type' => 'heading',
              'value' => 'Overview',
              'level' => 'H2',
              'style' => new Map<String, Object>{
                'margin-top' => '15px',
                'color' => '#374151'
              }
            },
            new Map<String, Object>{
              'type' => 'paragraph',
              'value' => 'Account Name: {{Account.Name}}',
              'style' => new Map<String, Object>()
            },
            new Map<String, Object>{
              'type' => 'paragraph',
              'value' => 'Industry: {{Account.Industry}}',
              'style' => new Map<String, Object>()
            }
          }
        }
      }
    };
    return JSON.serialize(template);
  }

  public static String getDemoInvoiceTemplateJson() {
    Map<String, Object> template = new Map<String, Object>{
      'dataSource' => new Map<String, Object>{
        'primaryObject' => 'Opportunity',
        'primaryTag' => 'Opportunity',
        'primaryFields' => new List<Object>{
          'Name',
          'StageName',
          'CloseDate',
          'Amount',
          'Account.Name'
        },
        'relatedSources' => new List<Object>{
          new Map<String, Object>{
            'label' => 'OpportunityLineItems',
            'tag' => 'OpportunityLineItems',
            'relationshipName' => 'OpportunityLineItems',
            'role' => 'ChildQuery',
            'fields' => new List<Object>{
              'Product2.Name',
              'Quantity',
              'TotalPrice'
            }
          }
        }
      },
      'pageSetup' => new Map<String, Object>{
        'size' => 'letter',
        'margin' => '0.5in'
      },
      'nodes' => new List<Object>{
        new Map<String, Object>{
          'type' => 'section',
          'style' => new Map<String, Object>{
            'background-color' => '#0176D3',
            'padding' => '20px'
          },
          'children' => new List<Object>{
            new Map<String, Object>{
              'type' => 'heading',
              'value' => 'Acme Inc.',
              'level' => 'H1',
              'style' => new Map<String, Object>{ 'color' => '#FFFFFF' }
            },
            new Map<String, Object>{
              'type' => 'paragraph',
              'value' => '123 Cloud Street, San Francisco, CA 94105',
              'style' => new Map<String, Object>{
                'color' => '#FFFFFF',
                'font-size' => '12px'
              }
            }
          }
        },
        new Map<String, Object>{
          'type' => 'section',
          'children' => new List<Object>{
            new Map<String, Object>{
              'type' => 'heading',
              'value' => 'Invoice Details',
              'level' => 'H2',
              'style' => new Map<String, Object>()
            },
            new Map<String, Object>{
              'type' => 'paragraph',
              'value' => 'Invoice #: {{Opportunity.Name}}',
              'style' => new Map<String, Object>{ 'margin-bottom' => '3px' }
            },
            new Map<String, Object>{
              'type' => 'paragraph',
              'value' => 'Stage: {{Opportunity.StageName}}',
              'style' => new Map<String, Object>{ 'margin-bottom' => '3px' }
            },
            new Map<String, Object>{
              'type' => 'paragraph',
              'value' => 'Due Date: {{Opportunity.CloseDate}}',
              'style' => new Map<String, Object>{ 'margin-bottom' => '3px' }
            },
            new Map<String, Object>{
              'type' => 'paragraph',
              'value' => 'Bill To: {{Opportunity.Account.Name}}',
              'style' => new Map<String, Object>{ 'margin-bottom' => '3px' }
            }
          }
        },
        new Map<String, Object>{
          'type' => 'section',
          'children' => new List<Object>{
            new Map<String, Object>{
              'type' => 'heading',
              'value' => 'Items',
              'level' => 'H2',
              'style' => new Map<String, Object>()
            },
            new Map<String, Object>{
              'type' => 'table',
              'style' => new Map<String, Object>(),
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'row',
                  'style' => new Map<String, Object>(),
                  'children' => new List<Object>{
                    new Map<String, Object>{
                      'type' => 'cell',
                      'value' => 'Item',
                      'style' => new Map<String, Object>{
                        'font-weight' => 'bold',
                        'background-color' => '#F4F6F9',
                        'padding' => '8px'
                      }
                    },
                    new Map<String, Object>{
                      'type' => 'cell',
                      'value' => 'Quantity',
                      'style' => new Map<String, Object>{
                        'font-weight' => 'bold',
                        'background-color' => '#F4F6F9',
                        'padding' => '8px'
                      }
                    },
                    new Map<String, Object>{
                      'type' => 'cell',
                      'value' => 'Price',
                      'style' => new Map<String, Object>{
                        'font-weight' => 'bold',
                        'background-color' => '#F4F6F9',
                        'padding' => '8px',
                        'text-align' => 'right'
                      }
                    }
                  }
                },
                new Map<String, Object>{
                  'type' => 'row',
                  'style' => new Map<String, Object>(),
                  'children' => new List<Object>{
                    new Map<String, Object>{
                      'type' => 'cell',
                      'value' => '{{OpportunityLineItems.Product2.Name}}',
                      'style' => new Map<String, Object>{ 'padding' => '8px' }
                    },
                    new Map<String, Object>{
                      'type' => 'cell',
                      'value' => '{{OpportunityLineItems.Quantity}}',
                      'style' => new Map<String, Object>{ 'padding' => '8px' }
                    },
                    new Map<String, Object>{
                      'type' => 'cell',
                      'value' => '{{OpportunityLineItems.TotalPrice}}',
                      'style' => new Map<String, Object>{
                        'padding' => '8px',
                        'text-align' => 'right'
                      }
                    }
                  }
                },
                new Map<String, Object>{
                  'type' => 'row',
                  'style' => new Map<String, Object>(),
                  'children' => new List<Object>{
                    new Map<String, Object>{
                      'type' => 'cell',
                      'value' => '',
                      'style' => new Map<String, Object>{ 'padding' => '8px' }
                    },
                    new Map<String, Object>{
                      'type' => 'cell',
                      'value' => 'Total',
                      'style' => new Map<String, Object>{
                        'padding' => '8px',
                        'font-weight' => 'bold'
                      }
                    },
                    new Map<String, Object>{
                      'type' => 'cell',
                      'value' => '{{Opportunity.Amount}}',
                      'style' => new Map<String, Object>{
                        'padding' => '8px',
                        'text-align' => 'right',
                        'font-weight' => 'bold',
                        'background-color' => '#F4F6F9'
                      }
                    }
                  }
                }
              }
            }
          }
        },
        new Map<String, Object>{
          'type' => 'section',
          'style' => new Map<String, Object>{
            'padding' => '20px',
            'background-color' => '#F9FAFB'
          },
          'children' => new List<Object>{
            new Map<String, Object>{
              'type' => 'paragraph',
              'value' => 'Payment Terms: Net 30 days',
              'style' => new Map<String, Object>{ 'font-size' => '12px' }
            },
            new Map<String, Object>{
              'type' => 'paragraph',
              'value' => 'Please make payment to: Acme Inc., Account #1234567890',
              'style' => new Map<String, Object>{ 'font-size' => '12px' }
            }
          }
        }
      }
    };
    return JSON.serialize(template);
  }

  public static String getDemoGeneralServiceAgreementTemplateJson() {
    // Page 1: Cover / Header + Parties + Preliminary Statements
    Map<String, Object> headerSection = new Map<String, Object>{
      'type' => 'section',
      'style' => new Map<String, Object>{
        'background-color' => '#F3F4F6',
        'padding' => '28px 32px',
        'border-bottom' => '3px solid #D1D5DB'
      },
      'children' => new List<Object>{
        new Map<String, Object>{
          'type' => 'heading',
          'value' => 'CONSULTING AGREEMENT',
          'level' => 'H1',
          'style' => new Map<String, Object>{
            'color' => '#111827',
            'text-align' => 'center',
            'letter-spacing' => '2px'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'Acme Corp. | www.acmecorp.com',
          'style' => new Map<String, Object>{
            'color' => '#6B7280',
            'font-size' => '12px',
            'text-align' => 'center'
          }
        }
      }
    };

    Map<String, Object> effectiveDateSection = new Map<String, Object>{
      'type' => 'section',
      'style' => new Map<String, Object>{ 'padding' => '20px' },
      'children' => new List<Object>{
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'THIS CONSULTING AGREEMENT (this "Agreement") is entered into as of {{Contract.StartDate}} (the "Effective Date"), by and between Acme Corp., a corporation duly organized and existing under applicable laws ("CONSULTANT"), and {{Account.Name}}, located at {{Account.BillingStreet}}, {{Account.BillingCity}}, {{Account.BillingCountry}} ("CLIENT"). CONSULTANT and CLIENT are sometimes referred to collectively as the "Parties", each being a "Party".',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'margin' => '0'
          }
        }
      }
    };

    Map<String, Object> preliminarySection = new Map<String, Object>{
      'type' => 'section',
      'style' => new Map<String, Object>{ 'padding' => '20px' },
      'children' => new List<Object>{
        new Map<String, Object>{
          'type' => 'heading',
          'value' => 'PRELIMINARY STATEMENTS',
          'level' => 'H2',
          'style' => new Map<String, Object>{
            'color' => '#374151',
            'text-align' => 'center',
            'margin' => '0 0 12px 0'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'WHEREAS, CONSULTANT is a corporation engaged in providing professional consulting, technology, and advisory services across multiple industries; and',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'margin' => '0 0 12px 0'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'WHEREAS, CLIENT is a business entity desiring to retain the consulting and advisory services of CONSULTANT for the purposes described herein; and',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'margin' => '0 0 12px 0'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'WHEREAS, the Parties enter into this Agreement in good faith, with the understanding that this Agreement shall serve as the foundation for a professional business relationship.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'margin' => '0 0 12px 0'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'NOW THEREFORE, in consideration of the mutual covenants and agreements set forth herein, the Parties agree as follows:',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'font-weight' => 'bold',
            'margin' => '0'
          }
        }
      }
    };

    Map<String, Object> contractDetailsSection = new Map<String, Object>{
      'type' => 'section',
      'style' => new Map<String, Object>{ 'padding' => '20px' },
      'children' => new List<Object>{
        new Map<String, Object>{
          'type' => 'heading',
          'value' => 'CONTRACT DETAILS',
          'level' => 'H2',
          'style' => new Map<String, Object>{ 'color' => '#374151' }
        },
        new Map<String, Object>{
          'type' => 'table',
          'style' => new Map<String, Object>{ 'width' => '100%' },
          'children' => new List<Object>{
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Contract Number',
                  'style' => new Map<String, Object>{
                    'font-weight' => 'bold',
                    'padding' => '8px',
                    'width' => '40%'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '{{Contract.ContractNumber}}',
                  'style' => new Map<String, Object>{ 'padding' => '8px' }
                }
              }
            },
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Status',
                  'style' => new Map<String, Object>{
                    'font-weight' => 'bold',
                    'padding' => '8px'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '{{Contract.Status}}',
                  'style' => new Map<String, Object>{ 'padding' => '8px' }
                }
              }
            },
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Start Date',
                  'style' => new Map<String, Object>{
                    'font-weight' => 'bold',
                    'padding' => '8px'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '{{Contract.StartDate}}',
                  'style' => new Map<String, Object>{ 'padding' => '8px' }
                }
              }
            },
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'End Date',
                  'style' => new Map<String, Object>{
                    'font-weight' => 'bold',
                    'padding' => '8px'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '{{Contract.EndDate}}',
                  'style' => new Map<String, Object>{ 'padding' => '8px' }
                }
              }
            },
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Client',
                  'style' => new Map<String, Object>{
                    'font-weight' => 'bold',
                    'padding' => '8px'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '{{Account.Name}}',
                  'style' => new Map<String, Object>{ 'padding' => '8px' }
                }
              }
            },
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Account Owner',
                  'style' => new Map<String, Object>{
                    'font-weight' => 'bold',
                    'padding' => '8px'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '{{Contract.Owner.Name}}',
                  'style' => new Map<String, Object>{ 'padding' => '8px' }
                }
              }
            },
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Contract Name',
                  'style' => new Map<String, Object>{
                    'font-weight' => 'bold',
                    'padding' => '8px'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '{{Contract.Name}}',
                  'style' => new Map<String, Object>{ 'padding' => '8px' }
                }
              }
            },
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Contract Term',
                  'style' => new Map<String, Object>{
                    'font-weight' => 'bold',
                    'padding' => '8px'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '{{Contract.ContractTerm}} months',
                  'style' => new Map<String, Object>{ 'padding' => '8px' }
                }
              }
            }
          }
        }
      }
    };

    Map<String, Object> section1 = new Map<String, Object>{
      'type' => 'section',
      'style' => new Map<String, Object>{ 'padding' => '20px' },
      'children' => new List<Object>{
        new Map<String, Object>{
          'type' => 'heading',
          'value' => '1. CONSULTANT',
          'level' => 'H2',
          'style' => new Map<String, Object>{ 'color' => '#374151' }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'In performing Services for CLIENT pursuant to this Agreement, CONSULTANT shall act in the capacity of an independent consultant and not as an employee, officer, or agent of CLIENT. CONSULTANT will not hold itself out to any person or entity as an employee, officer, or agent of CLIENT.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'As a consultant, CONSULTANT shall accept directions issued by an authorized officer of CLIENT pertaining to the goals to be attained and the results to be achieved. CONSULTANT shall act pursuant to its best judgment, in its sole discretion, to achieve the results requested by CLIENT. CLIENT shall provide CONSULTANT with the necessary access, data, and resources required to perform the Services described herein.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8'
          }
        }
      }
    };

    Map<String, Object> section2 = new Map<String, Object>{
      'type' => 'section',
      'style' => new Map<String, Object>{ 'padding' => '20px' },
      'children' => new List<Object>{
        new Map<String, Object>{
          'type' => 'heading',
          'value' => '2. CONSULTATION AND ADVISORY FEES',
          'level' => 'H2',
          'style' => new Map<String, Object>{ 'color' => '#374151' }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'In connection with Services rendered under this Agreement, CLIENT shall pay fees to CONSULTANT as outlined in this Agreement (Reference: {{Contract.ContractNumber}}) and as agreed upon by both Parties. The contract term for services shall be {{Contract.ContractTerm}} months unless amended in writing by both Parties.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'CLIENT shall reimburse CONSULTANT for all pre-approved costs and expenses incurred in connection with the Services, on a monthly basis, accompanied by appropriate supporting documentation.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8'
          }
        },
        new Map<String, Object>{
          'type' => 'table',
          'style' => new Map<String, Object>{ 'width' => '100%' },
          'children' => new List<Object>{
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Description',
                  'style' => new Map<String, Object>{
                    'font-weight' => 'bold',
                    'padding' => '8px'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Amount (USD)',
                  'style' => new Map<String, Object>{
                    'font-weight' => 'bold',
                    'padding' => '8px',
                    'text-align' => 'right'
                  }
                }
              }
            },
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Contract Term',
                  'style' => new Map<String, Object>{ 'padding' => '8px' }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '{{Contract.ContractTerm}} months',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'text-align' => 'right',
                    'font-weight' => 'bold'
                  }
                }
              }
            },
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Payment Due Date',
                  'style' => new Map<String, Object>{ 'padding' => '8px' }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '{{Contract.EndDate}}',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'text-align' => 'right'
                  }
                }
              }
            }
          }
        }
      }
    };

    Map<String, Object> section3 = new Map<String, Object>{
      'type' => 'section',
      'style' => new Map<String, Object>{ 'padding' => '20px' },
      'children' => new List<Object>{
        new Map<String, Object>{
          'type' => 'heading',
          'value' => '3. SERVICES TO BE RENDERED',
          'level' => 'H2',
          'style' => new Map<String, Object>{ 'color' => '#374151' }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'CONSULTANT agrees to render the following professional services to CLIENT during the term of this Agreement:',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'a) Technology consulting, systems analysis, and implementation advisory services as requested by CLIENT from time to time.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'padding-left' => '16px'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'b) Business process evaluation, optimization recommendations, and change management support.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'padding-left' => '16px'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'c) Strategic planning and project management support aligned with CLIENT\'s business objectives.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'padding-left' => '16px'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'd) Such other duties and obligations as may be agreed to in writing between the Parties from time to time during the term of this Agreement.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'padding-left' => '16px'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'All deliverables produced under this Agreement shall remain the intellectual property of CLIENT upon full payment of the agreed fees, unless otherwise specified in writing.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8'
          }
        }
      }
    };

    Map<String, Object> section4 = new Map<String, Object>{
      'type' => 'section',
      'style' => new Map<String, Object>{ 'padding' => '20px' },
      'children' => new List<Object>{
        new Map<String, Object>{
          'type' => 'heading',
          'value' => '4. TERM',
          'level' => 'H2',
          'style' => new Map<String, Object>{ 'color' => '#374151' }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'This Agreement shall commence on {{Contract.StartDate}} (the "Effective Date") and shall continue in full force and effect until {{Contract.EndDate}} (the "Expiration Date"), unless earlier terminated in accordance with the provisions hereof.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'Upon expiration of the initial term, this Agreement shall automatically renew for successive one (1) year periods unless either Party provides written notice of non-renewal no later than sixty (60) days prior to the expiration of the then-current term.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'Notwithstanding the foregoing, CONSULTANT shall retain the right to receive all fees earned and payable prior to the Expiration Date, regardless of termination.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8'
          }
        }
      }
    };

    Map<String, Object> section5 = new Map<String, Object>{
      'type' => 'section',
      'style' => new Map<String, Object>{ 'padding' => '20px' },
      'children' => new List<Object>{
        new Map<String, Object>{
          'type' => 'heading',
          'value' => '5. CLIENT\'S DUTIES AND OBLIGATIONS',
          'level' => 'H2',
          'style' => new Map<String, Object>{ 'color' => '#374151' }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'CLIENT, {{Account.Name}}, shall have the following duties and obligations under this Agreement:',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'a) CLIENT will cooperate fully and timely with CONSULTANT to enable CONSULTANT to perform its Services under this Agreement.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'padding-left' => '16px'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'b) CLIENT will act diligently and promptly in reviewing all materials, reports, and recommendations submitted by CONSULTANT.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'padding-left' => '16px'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'c) CLIENT will immediately give written notice to CONSULTANT of any material change in its financial condition or in the nature of its business operations.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'padding-left' => '16px'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'd) CLIENT will give full and accurate disclosure of all material facts reasonably necessary for CONSULTANT to perform the Services.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'padding-left' => '16px'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'e) CLIENT will promptly pay all compensation and reimbursements due to CONSULTANT under the provisions of this Agreement, in accordance with Section 2.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'padding-left' => '16px'
          }
        }
      }
    };

    Map<String, Object> section6 = new Map<String, Object>{
      'type' => 'section',
      'style' => new Map<String, Object>{ 'padding' => '20px' },
      'children' => new List<Object>{
        new Map<String, Object>{
          'type' => 'heading',
          'value' => '6. REPRESENTATIONS, WARRANTIES AND COVENANTS',
          'level' => 'H2',
          'style' => new Map<String, Object>{ 'color' => '#374151' }
        },
        new Map<String, Object>{
          'type' => 'heading',
          'value' => '6.1 CLIENT Representations',
          'level' => 'H3',
          'style' => new Map<String, Object>{
            'color' => '#4B5563',
            'font-size' => '13px'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'CLIENT represents, warrants, and covenants to CONSULTANT as follows:',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'a) CLIENT has the full authority, right, power, and legal capacity to enter into this Agreement. This Agreement is the legal, valid, and binding obligation of CLIENT enforceable in accordance with its respective terms.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'padding-left' => '16px'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'b) The business and operations of CLIENT have been and are being conducted in all material respects in accordance with all applicable laws, rules, and regulations.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'padding-left' => '16px'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'c) The performance of this Agreement shall not result in any breach of, or constitute a default under, any arrangement, agreement, or other instrument to which CLIENT is a party.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'padding-left' => '16px'
          }
        },
        new Map<String, Object>{
          'type' => 'heading',
          'value' => '6.2 CONSULTANT Representations',
          'level' => 'H3',
          'style' => new Map<String, Object>{
            'color' => '#4B5563',
            'font-size' => '13px'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'CONSULTANT represents, warrants, and covenants to CLIENT as follows:',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'a) CONSULTANT agrees to faithfully and professionally perform all duties reasonably required under the terms of this Agreement. CONSULTANT acknowledges that confidential and valuable information proprietary to CLIENT shall not be disclosed without prior written consent of CLIENT.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'padding-left' => '16px'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'b) In its performance hereunder, CONSULTANT and its agents shall be independent contractors. Payments to CONSULTANT shall not be subject to withholding taxes or other employment taxes.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'padding-left' => '16px'
          }
        }
      }
    };

    Map<String, Object> section7 = new Map<String, Object>{
      'type' => 'section',
      'style' => new Map<String, Object>{ 'padding' => '20px' },
      'children' => new List<Object>{
        new Map<String, Object>{
          'type' => 'heading',
          'value' => '7. CONFIDENTIALITY AND NON-DISCLOSURE',
          'level' => 'H2',
          'style' => new Map<String, Object>{ 'color' => '#374151' }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'Both Parties acknowledge that all proprietary information, business contacts, technical data, trade secrets, or other confidential information ("Confidential Information") disclosed during the term of this Agreement is the exclusive property of the disclosing Party.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'CLIENT irrevocably agrees not to circumvent, avoid, bypass, or obviate CONSULTANT or any of CONSULTANT\'s associates, directly or indirectly, to avoid payment of fees or commissions in any transaction introduced or facilitated by CONSULTANT.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'Any and all Confidential Information shall be presumed confidential and shared on a need-to-know basis only, except where otherwise agreed in writing or required by applicable law or court order.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8'
          }
        }
      }
    };

    Map<String, Object> section8 = new Map<String, Object>{
      'type' => 'section',
      'style' => new Map<String, Object>{ 'padding' => '20px' },
      'children' => new List<Object>{
        new Map<String, Object>{
          'type' => 'heading',
          'value' => '8. MISCELLANEOUS PROVISIONS',
          'level' => 'H2',
          'style' => new Map<String, Object>{ 'color' => '#374151' }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'a) Notice. All notices under this Agreement shall be in writing and deemed duly given upon personal delivery, the next business day if sent by overnight courier, or ten (10) business days after deposit in the postal system by registered or certified mail.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'padding-left' => '16px'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'b) Waiver. No provision of this Agreement shall be modified, waived, or discharged unless agreed to in writing and signed by both CONSULTANT and CLIENT.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'padding-left' => '16px'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'c) Whole Agreement. This Agreement constitutes the entire agreement between the Parties with respect to its subject matter and supersedes all prior agreements, representations, and understandings, whether oral or written.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'padding-left' => '16px'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'd) Choice of Law. This Agreement shall be governed by and construed in accordance with applicable laws of the jurisdiction in which CONSULTANT is incorporated.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'padding-left' => '16px'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'e) Arbitration. Any controversy or claim arising out of or relating to this Agreement shall be settled by arbitration. The prevailing party shall be entitled to recover all damages, expenses, and reasonable attorneys\' fees.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'padding-left' => '16px'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'f) Severability. The invalidity or unenforceability of any provision shall not affect the validity or enforceability of any other provision, which shall remain in full force and effect.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'padding-left' => '16px'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'g) Currency. All monetary references in this Agreement shall be deemed to be in United States Dollars (USD) unless otherwise stated.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'padding-left' => '16px'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'h) Multiple Counterparts. This Agreement may be executed in any number of counterparts, each of which shall be deemed an original and together shall constitute one instrument. A digitally signed or facsimile copy shall be legally binding.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'padding-left' => '16px'
          }
        }
      }
    };

    Map<String, Object> signatureSection = new Map<String, Object>{
      'type' => 'section',
      'style' => new Map<String, Object>{
        'padding' => '24px',
        'page-break-before' => 'always',
        'border-top' => '2px solid #D1D5DB'
      },
      'children' => new List<Object>{
        new Map<String, Object>{
          'type' => 'heading',
          'value' => 'IN WITNESS WHEREOF',
          'level' => 'H2',
          'style' => new Map<String, Object>{
            'color' => '#374151',
            'text-align' => 'center'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'Each of the Parties has executed this Consulting Agreement by its duly authorized officer. By signing below, each signatory warrants that they have complete authority to enter into this Agreement on behalf of the indicated company.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'text-align' => 'center'
          }
        },
        new Map<String, Object>{
          'type' => 'table',
          'style' => new Map<String, Object>{ 'width' => '100%' },
          'children' => new List<Object>{
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'ACME CORP.\n\n\nBy: _________________________\n\nName: {{Contract.Owner.Name}}\n\nTitle: Authorized Signatory\n\nDate: {{Contract.StartDate}}',
                  'style' => new Map<String, Object>{
                    'padding' => '16px',
                    'vertical-align' => 'top'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '{{Account.Name}}\n\n\nBy: _________________________\n\nName: ______________________\n\nTitle: Authorized Signatory\n\nDate: {{Contract.StartDate}}',
                  'style' => new Map<String, Object>{
                    'padding' => '16px',
                    'vertical-align' => 'top'
                  }
                }
              }
            }
          }
        }
      }
    };

    Map<String, Object> footerSection = new Map<String, Object>{
      'type' => 'section',
      'style' => new Map<String, Object>{ 'padding' => '12px' },
      'children' => new List<Object>{
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'Contract Ref: {{Contract.ContractNumber}} | Prepared for: {{Account.Name}} | Generated by Acme Corp. Document System',
          'style' => new Map<String, Object>{
            'font-size' => '10px',
            'color' => '#6B7280',
            'text-align' => 'center'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'This is a system-generated agreement. Please review all terms carefully before signing.',
          'style' => new Map<String, Object>{
            'font-size' => '10px',
            'color' => '#9CA3AF',
            'text-align' => 'center'
          }
        }
      }
    };

    Map<String, Object> template = new Map<String, Object>{
      'dataSource' => new Map<String, Object>{
        'primaryObject' => 'Contract',
        'primaryTag' => 'Contract',
        'primaryFields' => new List<Object>{
          'ContractNumber',
          'Status',
          'StartDate',
          'EndDate',
          'Name',
          'ContractTerm',
          'Owner.Name'
        },
        'relatedSources' => new List<Object>{
          new Map<String, Object>{
            'label' => 'Account',
            'tag' => 'Account',
            'relationshipName' => 'Account',
            'role' => 'ParentLookup',
            'childObject' => 'Account',
            'fields' => new List<Object>{
              'Name',
              'BillingStreet',
              'BillingCity',
              'BillingCountry'
            }
          }
        }
      },
      'nodes' => new List<Object>{
        headerSection,
        effectiveDateSection,
        preliminarySection,
        contractDetailsSection,
        section1,
        section2,
        section3,
        section4,
        section5,
        section6,
        section7,
        section8,
        signatureSection,
        footerSection
      }
    };

    return JSON.serialize(template);
  }
  public static String getDemoEnterpriseQuoteTemplateJson() {
    Map<String, Object> headerSection = new Map<String, Object>{
      'type' => 'section',
      'style' => new Map<String, Object>{
        'background-color' => '#1E3A5F',
        'padding' => '28px 32px'
      },
      'children' => new List<Object>{
        new Map<String, Object>{
          'type' => 'heading',
          'value' => 'SALES QUOTATION',
          'level' => 'H1',
          'style' => new Map<String, Object>{
            'color' => '#FFFFFF',
            'text-align' => 'center',
            'letter-spacing' => '2px'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'Acme Corp. | 123 Business Ave, San Francisco, CA 94105 | sales@acmecorp.com',
          'style' => new Map<String, Object>{
            'color' => '#93C5FD',
            'font-size' => '11px',
            'text-align' => 'center'
          }
        }
      }
    };

    Map<String, Object> metaSection = new Map<String, Object>{
      'type' => 'section',
      'style' => new Map<String, Object>{
        'background-color' => '#FFFFFF',
        'padding' => '20px 0px'
      },
      'children' => new List<Object>{
        new Map<String, Object>{
          'type' => 'table',
          'style' => new Map<String, Object>{ 'width' => '100%' },
          'children' => new List<Object>{
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'QUOTE INFORMATION',
                  'style' => new Map<String, Object>{
                    'font-weight' => 'bold',
                    'background-color' => '#1E3A5F',
                    'color' => '#FFFFFF',
                    'padding' => '8px',
                    'width' => '50%'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'BILL TO',
                  'style' => new Map<String, Object>{
                    'font-weight' => 'bold',
                    'background-color' => '#1E3A5F',
                    'color' => '#FFFFFF',
                    'padding' => '8px',
                    'width' => '50%'
                  }
                }
              }
            },
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Quote Number: {{Quote.QuoteNumber}}',
                  'style' => new Map<String, Object>{ 'padding' => '8px' }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Company: {{Account.Name}}',
                  'style' => new Map<String, Object>{ 'padding' => '8px' }
                }
              }
            },
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Quote Name: {{Quote.Name}}',
                  'style' => new Map<String, Object>{ 'padding' => '8px' }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Industry: {{Account.Industry}}',
                  'style' => new Map<String, Object>{ 'padding' => '8px' }
                }
              }
            },
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Status: {{Quote.Status}}',
                  'style' => new Map<String, Object>{ 'padding' => '8px' }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Billing Address: {{Quote.BillingStreet}}, {{Quote.BillingCity}}, {{Quote.BillingCountry}}',
                  'style' => new Map<String, Object>{ 'padding' => '8px' }
                }
              }
            },
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Expiration Date: {{Quote.ExpirationDate}}',
                  'style' => new Map<String, Object>{ 'padding' => '8px' }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Phone: {{Account.Phone}}',
                  'style' => new Map<String, Object>{ 'padding' => '8px' }
                }
              }
            },
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Prepared By: {{User.Name}}',
                  'style' => new Map<String, Object>{ 'padding' => '8px' }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Shipping Address: {{Quote.ShippingStreet}}, {{Quote.ShippingCity}}, {{Quote.ShippingCountry}}',
                  'style' => new Map<String, Object>{ 'padding' => '8px' }
                }
              }
            },
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Opportunity: {{Opportunity.Name}}',
                  'style' => new Map<String, Object>{ 'padding' => '8px' }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Opp. Close Date: {{Opportunity.CloseDate}}',
                  'style' => new Map<String, Object>{ 'padding' => '8px' }
                }
              }
            }
          }
        }
      }
    };

    Map<String, Object> introSection = new Map<String, Object>{
      'type' => 'section',
      'style' => new Map<String, Object>{
        'background-color' => '#FFFFFF',
        'padding' => '20px 0px'
      },
      'children' => new List<Object>{
        new Map<String, Object>{
          'type' => 'heading',
          'value' => 'Dear {{Account.Name}},',
          'level' => 'H2',
          'style' => new Map<String, Object>{
            'color' => '#1E3A5F',
            'margin' => '0 0 12px 0'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'Thank you for the opportunity to present this quotation. Acme Corp. is pleased to provide the following proposal for products and services as discussed with your team. This quotation is valid until {{Quote.ExpirationDate}} and has been prepared specifically for {{Account.Name}} based on your stated requirements.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'margin' => '0 0 12px 0'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'This quotation is linked to Opportunity "{{Opportunity.Name}}" currently at stage "{{Opportunity.StageName}}". Please review the itemized list below and contact your account manager {{User.Name}} for any clarifications.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'margin' => '0'
          }
        }
      }
    };

    Map<String, Object> lineItemsSection = new Map<String, Object>{
      'type' => 'section',
      'style' => new Map<String, Object>{
        'background-color' => '#FFFFFF',
        'padding' => '20px 0px'
      },
      'children' => new List<Object>{
        new Map<String, Object>{
          'type' => 'heading',
          'value' => 'Quoted Products & Services',
          'level' => 'H2',
          'style' => new Map<String, Object>{
            'color' => '#1E3A5F',
            'margin' => '0 0 12px 0'
          }
        },
        new Map<String, Object>{
          'type' => 'table',
          'style' => new Map<String, Object>{ 'width' => '100%' },
          'children' => new List<Object>{
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '#',
                  'style' => new Map<String, Object>{
                    'font-weight' => 'bold',
                    'background-color' => '#1E3A5F',
                    'color' => '#FFFFFF',
                    'padding' => '8px',
                    'width' => '4%'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Product / Service',
                  'style' => new Map<String, Object>{
                    'font-weight' => 'bold',
                    'background-color' => '#1E3A5F',
                    'color' => '#FFFFFF',
                    'padding' => '8px',
                    'width' => '22%'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Description',
                  'style' => new Map<String, Object>{
                    'font-weight' => 'bold',
                    'background-color' => '#1E3A5F',
                    'color' => '#FFFFFF',
                    'padding' => '8px',
                    'width' => '24%'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Qty',
                  'style' => new Map<String, Object>{
                    'font-weight' => 'bold',
                    'background-color' => '#1E3A5F',
                    'color' => '#FFFFFF',
                    'padding' => '8px',
                    'text-align' => 'center',
                    'width' => '12%'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Unit Price',
                  'style' => new Map<String, Object>{
                    'font-weight' => 'bold',
                    'background-color' => '#1E3A5F',
                    'color' => '#FFFFFF',
                    'padding' => '8px',
                    'text-align' => 'right',
                    'width' => '14%'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Discount',
                  'style' => new Map<String, Object>{
                    'font-weight' => 'bold',
                    'background-color' => '#1E3A5F',
                    'color' => '#FFFFFF',
                    'padding' => '8px',
                    'text-align' => 'right',
                    'width' => '12%'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Total',
                  'style' => new Map<String, Object>{
                    'font-weight' => 'bold',
                    'background-color' => '#1E3A5F',
                    'color' => '#FFFFFF',
                    'padding' => '8px',
                    'text-align' => 'right',
                    'width' => '12%'
                  }
                }
              }
            },
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '1',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'vertical-align' => 'top',
                    'width' => '4%'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '{{QuoteLineItems.Product2.Name}}',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'vertical-align' => 'top',
                    'width' => '22%'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '{{QuoteLineItems.Description}}',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'vertical-align' => 'top',
                    'width' => '24%'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '{{QuoteLineItems.Quantity}}',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'text-align' => 'center',
                    'vertical-align' => 'top',
                    'width' => '12%'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '{{QuoteLineItems.UnitPrice}}',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'text-align' => 'right',
                    'vertical-align' => 'top',
                    'width' => '14%'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '{{QuoteLineItems.Discount}}%',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'text-align' => 'right',
                    'vertical-align' => 'top',
                    'width' => '12%'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '{{QuoteLineItems.TotalPrice}}',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'text-align' => 'right',
                    'vertical-align' => 'top',
                    'width' => '12%'
                  }
                }
              }
            }
          }
        }
      }
    };

    Map<String, Object> pricingSection = new Map<String, Object>{
      'type' => 'section',
      'style' => new Map<String, Object>{
        'background-color' => '#FFFFFF',
        'padding' => '8px 0px',
        'page-break-before' => 'always'
      },
      'children' => new List<Object>{
        new Map<String, Object>{
          'type' => 'heading',
          'value' => 'Pricing Summary',
          'level' => 'H2',
          'style' => new Map<String, Object>{ 'color' => '#1E3A5F' }
        },
        new Map<String, Object>{
          'type' => 'table',
          'style' => new Map<String, Object>{ 'width' => '50%' },
          'children' => new List<Object>{
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Subtotal',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'background-color' => '#F1F5F9'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '{{Quote.Subtotal}}',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'text-align' => 'right',
                    'background-color' => '#F1F5F9'
                  }
                }
              }
            },
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Discount',
                  'style' => new Map<String, Object>{ 'padding' => '8px' }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '{{Quote.Discount}}%',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'text-align' => 'right'
                  }
                }
              }
            },
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Tax',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'background-color' => '#F1F5F9'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '{{Quote.Tax}}',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'text-align' => 'right',
                    'background-color' => '#F1F5F9'
                  }
                }
              }
            },
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'GRAND TOTAL',
                  'style' => new Map<String, Object>{
                    'padding' => '10px 8px',
                    'font-weight' => 'bold',
                    'background-color' => '#1E3A5F',
                    'color' => '#FFFFFF'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '{{Quote.GrandTotal}}',
                  'style' => new Map<String, Object>{
                    'padding' => '10px 8px',
                    'text-align' => 'right',
                    'font-weight' => 'bold',
                    'background-color' => '#1E3A5F',
                    'color' => '#FFFFFF'
                  }
                }
              }
            }
          }
        }
      }
    };

    Map<String, Object> termsSection = new Map<String, Object>{
      'type' => 'section',
      'style' => new Map<String, Object>{
        'background-color' => '#FFFFFF',
        'padding' => '20px 0px'
      },
      'children' => new List<Object>{
        new Map<String, Object>{
          'type' => 'heading',
          'value' => 'Terms & Conditions',
          'level' => 'H2',
          'style' => new Map<String, Object>{ 'color' => '#1E3A5F' }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => '1. Validity: This quotation is valid until {{Quote.ExpirationDate}}. After this date, prices and availability are subject to change without notice.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'padding-left' => '16px'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => '2. Payment Terms: Payment is due within 30 days of invoice date (Net 30). Late payments are subject to a 1.5% monthly interest charge.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'padding-left' => '16px'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => '3. Delivery: Estimated delivery timelines will be confirmed upon receipt of a signed purchase order. Delivery timelines are subject to stock availability and shipping conditions.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'padding-left' => '16px'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => '4. Warranty: All products are covered by the standard manufacturer warranty. Service agreements are governed by the terms outlined in the associated Service Level Agreement (SLA).',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'padding-left' => '16px'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => '5. Cancellation: Orders cancelled after confirmation may be subject to a cancellation fee of up to 20% of the total order value.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'padding-left' => '16px'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => '6. Governing Law: This quotation and any resulting agreement shall be governed by the laws of the State of California, USA.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'padding-left' => '16px'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => '7. Confidentiality: This quotation is intended solely for {{Account.Name}} and may not be shared with third parties without the written consent of Acme Corp.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'padding-left' => '16px'
          }
        }
      }
    };

    Map<String, Object> signatureSection = new Map<String, Object>{
      'type' => 'section',
      'style' => new Map<String, Object>{
        'background-color' => '#FFFFFF',
        'padding' => '24px 0px',
        'page-break-before' => 'always'
      },
      'children' => new List<Object>{
        new Map<String, Object>{
          'type' => 'heading',
          'value' => 'Acceptance of Quotation',
          'level' => 'H2',
          'style' => new Map<String, Object>{
            'color' => '#1E3A5F',
            'text-align' => 'center'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'By signing below, {{Account.Name}} agrees to the terms and conditions outlined in this quotation and authorizes Acme Corp. to proceed with the order.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'text-align' => 'center'
          }
        },
        new Map<String, Object>{
          'type' => 'table',
          'style' => new Map<String, Object>{ 'width' => '100%' },
          'children' => new List<Object>{
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'ACME CORP.\n\n\nSignature: _________________________\n\nName: {{User.Name}}\n\nTitle: Sales Representative\n\nDate: ______________________',
                  'style' => new Map<String, Object>{
                    'padding' => '16px',
                    'vertical-align' => 'top',
                    'width' => '50%'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '{{Account.Name}}\n\n\nSignature: _________________________\n\nName: ______________________\n\nTitle: ______________________\n\nDate: ______________________',
                  'style' => new Map<String, Object>{
                    'padding' => '16px',
                    'vertical-align' => 'top',
                    'width' => '50%'
                  }
                }
              }
            }
          }
        }
      }
    };

    Map<String, Object> footerSection = new Map<String, Object>{
      'type' => 'section',
      'style' => new Map<String, Object>{
        'background-color' => '#1E3A5F',
        'padding' => '12px 0px'
      },
      'children' => new List<Object>{
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'Quote Ref: {{Quote.QuoteNumber}} | Prepared for: {{Account.Name}} | Account Manager: {{User.Name}}',
          'style' => new Map<String, Object>{
            'font-size' => '10px',
            'color' => '#93C5FD',
            'text-align' => 'center'
          }
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'This is a system-generated quotation. For queries, contact sales@acmecorp.com',
          'style' => new Map<String, Object>{
            'font-size' => '10px',
            'color' => '#BFDBFE',
            'text-align' => 'center'
          }
        }
      }
    };

    Map<String, Object> template = new Map<String, Object>{
      'dataSource' => new Map<String, Object>{
        'primaryObject' => 'Quote',
        'primaryTag' => 'Quote',
        'primaryFields' => new List<Object>{
          'QuoteNumber',
          'Name',
          'Status',
          'BillingStreet',
          'BillingCity',
          'BillingCountry',
          'ShippingStreet',
          'ShippingCity',
          'ShippingCountry',
          'ExpirationDate',
          'Subtotal',
          'Discount',
          'Tax',
          'GrandTotal'
        },
        'relatedSources' => new List<Object>{
          new Map<String, Object>{
            'label' => 'QuoteLineItems',
            'tag' => 'QuoteLineItems',
            'relationshipName' => 'QuoteLineItems',
            'role' => 'ChildQuery',
            'fields' => new List<Object>{
              'Product2.Name',
              'Description',
              'Quantity',
              'UnitPrice',
              'Discount',
              'TotalPrice'
            }
          },
          new Map<String, Object>{
            'label' => 'Opportunity',
            'tag' => 'Opportunity',
            'relationshipName' => 'Opportunity',
            'role' => 'ParentLookup',
            'childObject' => 'Opportunity',
            'fields' => new List<Object>{ 'Name', 'StageName', 'CloseDate' }
          },
          new Map<String, Object>{
            'label' => 'Account',
            'tag' => 'Account',
            'relationshipName' => 'Account',
            'role' => 'ParentLookup',
            'childObject' => 'Account',
            'fields' => new List<Object>{ 'Name', 'Industry', 'Phone' }
          }
        }
      },
      'nodes' => new List<Object>{
        headerSection,
        metaSection,
        introSection,
        lineItemsSection,
        pricingSection,
        termsSection,
        signatureSection,
        footerSection
      }
    };

    return JSON.serialize(template);
  }
  public static String getDemoOfferLetterTemplateJson() {
    Map<String, Object> headerSection = new Map<String, Object>{
      'type' => 'section',
      'style' => new Map<String, Object>{
        'background-color' => '#0176D3',
        'padding' => '16px 24px',
        'display' => 'flex',
        'justify-content' => 'space-between',
        'align-items' => 'center'
      },
      'children' => new List<Object>{
        new Map<String, Object>{
          'type' => 'heading',
          'value' => 'Acme Corp.',
          'level' => 'H2',
          'style' => new Map<String, Object>{
            'color' => '#FFFFFF',
            'margin' => '0'
          },
          'inlineLinks' => new List<Object>()
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'info@acmecorp.com  |  +1 800 123 4567',
          'style' => new Map<String, Object>{
            'color' => '#FFFFFF',
            'font-size' => '11px',
            'text-align' => 'right'
          },
          'inlineLinks' => new List<Object>()
        }
      }
    };

    Map<String, Object> addressSection = new Map<String, Object>{
      'type' => 'section',
      'style' => new Map<String, Object>{ 'padding' => '24px 0px' },
      'children' => new List<Object>{
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'Date: {{Contact.CreatedDate}}',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'color' => '#374151'
          },
          'inlineLinks' => new List<Object>()
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'To,',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'margin-top' => '12px'
          },
          'inlineLinks' => new List<Object>()
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => '{{Contact.FirstName}} {{Contact.LastName}}',
          'style' => new Map<String, Object>{
            'font-size' => '13px',
            'font-weight' => 'bold'
          },
          'inlineLinks' => new List<Object>()
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => '{{Contact.MailingStreet}}, {{Contact.MailingCity}}, {{Contact.MailingCountry}}',
          'style' => new Map<String, Object>{ 'font-size' => '12px' },
          'inlineLinks' => new List<Object>()
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'Email: {{Contact.Email}}',
          'style' => new Map<String, Object>{ 'font-size' => '12px' },
          'inlineLinks' => new List<Object>()
        }
      }
    };

    Map<String, Object> bodySection = new Map<String, Object>{
      'type' => 'section',
      'style' => new Map<String, Object>{ 'padding' => '0px 0px 20px 0px' },
      'children' => new List<Object>{
        new Map<String, Object>{
          'type' => 'heading',
          'value' => 'Subject: Offer of Full-Time Employment \u2014 {{Contact.Title}}',
          'level' => 'H3',
          'style' => new Map<String, Object>{
            'color' => '#0176D3',
            'font-size' => '14px'
          },
          'inlineLinks' => new List<Object>()
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'Dear {{Contact.FirstName}},',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'font-weight' => 'bold',
            'margin-top' => '12px'
          },
          'inlineLinks' => new List<Object>()
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'We are delighted to offer you the full-time position of {{Contact.Title}} at Acme Corp. Upon successful completion of your background verification, you will be part of our growing team. We are confident you will be a great fit with our team culture and contribute meaningfully to our Client Projects.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8'
          },
          'inlineLinks' => new List<Object>()
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'Your effective date of joining will be [Date of Joining]. The total annual Cost to Company (CTC) is outlined in the compensation breakdown below.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8'
          },
          'inlineLinks' => new List<Object>()
        }
      }
    };

    Map<String, Object> ctcHeadingSection = new Map<String, Object>{
      'type' => 'section',
      'style' => new Map<String, Object>{ 'padding' => '20px 0px' },
      'children' => new List<Object>{
        new Map<String, Object>{
          'type' => 'heading',
          'value' => 'Compensation Breakdown: {{Contact.Title}} \u2014 {{Contact.FirstName}} {{Contact.LastName}}',
          'level' => 'H2',
          'style' => new Map<String, Object>{
            'color' => '#111827',
            'font-size' => '15px'
          },
          'inlineLinks' => new List<Object>()
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'Total Annual Cost to Company (CTC): [Amount]',
          'style' => new Map<String, Object>{
            'font-size' => '13px',
            'font-weight' => 'bold',
            'color' => '#0176D3',
            'margin-top' => '8px'
          },
          'inlineLinks' => new List<Object>()
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'This document provides the detailed annual compensation structure, effective from [Date of Joining].',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'color' => '#6B7280'
          },
          'inlineLinks' => new List<Object>()
        }
      }
    };

    Map<String, Object> compensationTableSection = new Map<String, Object>{
      'type' => 'section',
      'style' => new Map<String, Object>{ 'padding' => '0px 0px 20px 0px' },
      'children' => new List<Object>{
        new Map<String, Object>{
          'type' => 'table',
          'style' => new Map<String, Object>{ 'width' => '100%' },
          'children' => new List<Object>{
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Component',
                  'style' => new Map<String, Object>{
                    'font-weight' => 'bold',
                    'background-color' => '#E5E7EB',
                    'padding' => '8px',
                    'width' => '35%'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Monthly Amount (INR)',
                  'style' => new Map<String, Object>{
                    'font-weight' => 'bold',
                    'background-color' => '#E5E7EB',
                    'padding' => '8px',
                    'text-align' => 'right'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Annual Amount (INR)',
                  'style' => new Map<String, Object>{
                    'font-weight' => 'bold',
                    'background-color' => '#E5E7EB',
                    'padding' => '8px',
                    'text-align' => 'right'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Details',
                  'style' => new Map<String, Object>{
                    'font-weight' => 'bold',
                    'background-color' => '#E5E7EB',
                    'padding' => '8px'
                  }
                }
              }
            },
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'A. Fixed Components (Gross Salary)',
                  'style' => new Map<String, Object>{
                    'font-weight' => 'bold',
                    'background-color' => '#DBEAFE',
                    'padding' => '6px 8px',
                    'color' => '#1E3A5F'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '',
                  'style' => new Map<String, Object>{
                    'background-color' => '#DBEAFE',
                    'padding' => '6px 8px'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '',
                  'style' => new Map<String, Object>{
                    'background-color' => '#DBEAFE',
                    'padding' => '6px 8px'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '',
                  'style' => new Map<String, Object>{
                    'background-color' => '#DBEAFE',
                    'padding' => '6px 8px'
                  }
                }
              }
            },
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '1. Basic Salary',
                  'style' => new Map<String, Object>{ 'padding' => '8px' }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '[Amount]',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'text-align' => 'right'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '[Amount]',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'text-align' => 'right'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Base pay component.',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'color' => '#6B7280'
                  }
                }
              }
            },
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '2. House Rent Allowance (HRA)',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'background-color' => '#F9FAFB'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '[Amount]',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'text-align' => 'right',
                    'background-color' => '#F9FAFB'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '[Amount]',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'text-align' => 'right',
                    'background-color' => '#F9FAFB'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '40% of Fixed Pay (for calculation purposes).',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'color' => '#6B7280',
                    'background-color' => '#F9FAFB'
                  }
                }
              }
            },
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '3. Special Allowance',
                  'style' => new Map<String, Object>{ 'padding' => '8px' }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '[Amount]',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'text-align' => 'right'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '[Amount]',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'text-align' => 'right'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Includes conveyance, medical, and balancing components.',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'color' => '#6B7280'
                  }
                }
              }
            },
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'TOTAL FIXED COMPENSATION (Gross)',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'font-weight' => 'bold',
                    'background-color' => '#F3F4F6'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '[Amount]',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'text-align' => 'right',
                    'font-weight' => 'bold',
                    'background-color' => '#F3F4F6'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '[Amount]',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'text-align' => 'right',
                    'font-weight' => 'bold',
                    'background-color' => '#F3F4F6'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Before mandatory deductions.',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'font-weight' => 'bold',
                    'background-color' => '#F3F4F6'
                  }
                }
              }
            },
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'B. Statutory & Employer Contributions (Included in CTC)',
                  'style' => new Map<String, Object>{
                    'font-weight' => 'bold',
                    'background-color' => '#DBEAFE',
                    'padding' => '6px 8px',
                    'color' => '#1E3A5F'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '',
                  'style' => new Map<String, Object>{
                    'background-color' => '#DBEAFE',
                    'padding' => '6px 8px'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '',
                  'style' => new Map<String, Object>{
                    'background-color' => '#DBEAFE',
                    'padding' => '6px 8px'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '',
                  'style' => new Map<String, Object>{
                    'background-color' => '#DBEAFE',
                    'padding' => '6px 8px'
                  }
                }
              }
            },
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '4. Employer Provident Fund (PF)',
                  'style' => new Map<String, Object>{ 'padding' => '8px' }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '[Amount]',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'text-align' => 'right'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '[Amount]',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'text-align' => 'right'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Employer\'s contribution (calculated on Basic).',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'color' => '#6B7280'
                  }
                }
              }
            },
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '5. Gratuity Contribution',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'background-color' => '#F9FAFB'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '[Amount]',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'text-align' => 'right',
                    'background-color' => '#F9FAFB'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '[Amount]',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'text-align' => 'right',
                    'background-color' => '#F9FAFB'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Statutory benefit (calculated per law/company policy).',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'color' => '#6B7280',
                    'background-color' => '#F9FAFB'
                  }
                }
              }
            },
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'C. Variable Components',
                  'style' => new Map<String, Object>{
                    'font-weight' => 'bold',
                    'background-color' => '#DBEAFE',
                    'padding' => '6px 8px',
                    'color' => '#1E3A5F'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '',
                  'style' => new Map<String, Object>{
                    'background-color' => '#DBEAFE',
                    'padding' => '6px 8px'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '',
                  'style' => new Map<String, Object>{
                    'background-color' => '#DBEAFE',
                    'padding' => '6px 8px'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '',
                  'style' => new Map<String, Object>{
                    'background-color' => '#DBEAFE',
                    'padding' => '6px 8px'
                  }
                }
              }
            },
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '6. Annual Performance Bonus',
                  'style' => new Map<String, Object>{ 'padding' => '8px' }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '\u2014',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'text-align' => 'right',
                    'color' => '#9CA3AF'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '[Amount]',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'text-align' => 'right'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Target bonus (10% of CTC), subject to performance.',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'color' => '#6B7280'
                  }
                }
              }
            },
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'TOTAL ANNUAL COMPENSATION (CTC)',
                  'style' => new Map<String, Object>{
                    'padding' => '10px 8px',
                    'font-weight' => 'bold',
                    'background-color' => '#0176D3',
                    'color' => '#FFFFFF'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '',
                  'style' => new Map<String, Object>{
                    'padding' => '10px 8px',
                    'background-color' => '#0176D3'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '[Amount]',
                  'style' => new Map<String, Object>{
                    'padding' => '10px 8px',
                    'text-align' => 'right',
                    'font-weight' => 'bold',
                    'background-color' => '#0176D3',
                    'color' => '#FFFFFF'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Cost to Company (A + C)',
                  'style' => new Map<String, Object>{
                    'padding' => '10px 8px',
                    'background-color' => '#0176D3',
                    'color' => '#FFFFFF'
                  }
                }
              }
            }
          }
        }
      }
    };

    Map<String, Object> deductionsSection = new Map<String, Object>{
      'type' => 'section',
      'style' => new Map<String, Object>{ 'padding' => '20px 0px' },
      'children' => new List<Object>{
        new Map<String, Object>{
          'type' => 'heading',
          'value' => 'Deductions (Approximate Monthly)',
          'level' => 'H2',
          'style' => new Map<String, Object>{
            'color' => '#111827',
            'font-size' => '14px'
          },
          'inlineLinks' => new List<Object>()
        },
        new Map<String, Object>{
          'type' => 'table',
          'style' => new Map<String, Object>{ 'width' => '100%' },
          'children' => new List<Object>{
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Deduction',
                  'style' => new Map<String, Object>{
                    'font-weight' => 'bold',
                    'background-color' => '#E5E7EB',
                    'padding' => '8px',
                    'width' => '35%'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Monthly Amount (Approx.)',
                  'style' => new Map<String, Object>{
                    'font-weight' => 'bold',
                    'background-color' => '#E5E7EB',
                    'padding' => '8px',
                    'text-align' => 'right'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Annual Amount (Approx.)',
                  'style' => new Map<String, Object>{
                    'font-weight' => 'bold',
                    'background-color' => '#E5E7EB',
                    'padding' => '8px',
                    'text-align' => 'right'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Note',
                  'style' => new Map<String, Object>{
                    'font-weight' => 'bold',
                    'background-color' => '#E5E7EB',
                    'padding' => '8px'
                  }
                }
              }
            },
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Employee Provident Fund (PF)',
                  'style' => new Map<String, Object>{ 'padding' => '8px' }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '[Amount]',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'text-align' => 'right'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '[Amount]',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'text-align' => 'right'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Employee\'s contribution.',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'color' => '#6B7280'
                  }
                }
              }
            },
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Professional Tax (PT)',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'background-color' => '#F9FAFB'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '[Amount]',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'text-align' => 'right',
                    'background-color' => '#F9FAFB'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '[Amount]',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'text-align' => 'right',
                    'background-color' => '#F9FAFB'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Fixed, may vary by state.',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'color' => '#6B7280',
                    'background-color' => '#F9FAFB'
                  }
                }
              }
            },
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'TOTAL DEDUCTIONS',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'font-weight' => 'bold',
                    'background-color' => '#F3F4F6'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '[Amount]',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'text-align' => 'right',
                    'font-weight' => 'bold',
                    'background-color' => '#F3F4F6'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '[Amount]',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'text-align' => 'right',
                    'font-weight' => 'bold',
                    'background-color' => '#F3F4F6'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '',
                  'style' => new Map<String, Object>{
                    'padding' => '8px',
                    'background-color' => '#F3F4F6'
                  }
                }
              }
            },
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Estimated Net Take-Home',
                  'style' => new Map<String, Object>{
                    'padding' => '10px 8px',
                    'font-weight' => 'bold',
                    'background-color' => '#0176D3',
                    'color' => '#FFFFFF'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '[Amount]',
                  'style' => new Map<String, Object>{
                    'padding' => '10px 8px',
                    'text-align' => 'right',
                    'font-weight' => 'bold',
                    'background-color' => '#0176D3',
                    'color' => '#FFFFFF'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '[Amount]',
                  'style' => new Map<String, Object>{
                    'padding' => '10px 8px',
                    'text-align' => 'right',
                    'font-weight' => 'bold',
                    'background-color' => '#0176D3',
                    'color' => '#FFFFFF'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '(Monthly Gross - Deductions), excluding annual bonus.',
                  'style' => new Map<String, Object>{
                    'padding' => '10px 8px',
                    'background-color' => '#0176D3',
                    'color' => '#FFFFFF'
                  }
                }
              }
            }
          }
        }
      }
    };

    Map<String, Object> disclaimerSection = new Map<String, Object>{
      'type' => 'section',
      'style' => new Map<String, Object>{
        'background-color' => '#FEF9C3',
        'padding' => '16px 32px'
      },
      'children' => new List<Object>{
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'Disclaimer: The Estimated Net Take-Home is approximate and does not include the variable bonus component. Final figures are subject to change based on actual tax declarations, tax regulations, and company policy adjustments.',
          'style' => new Map<String, Object>{
            'font-size' => '11px',
            'color' => '#78350F',
            'line-height' => '1.8',
            'font-style' => 'italic'
          },
          'inlineLinks' => new List<Object>()
        }
      }
    };

    Map<String, Object> termsSection = new Map<String, Object>{
      'type' => 'section',
      'style' => new Map<String, Object>{ 'padding' => '20px 0px' },
      'children' => new List<Object>{
        new Map<String, Object>{
          'type' => 'heading',
          'value' => 'Terms & Conditions',
          'level' => 'H2',
          'style' => new Map<String, Object>{
            'color' => '#0176D3',
            'font-size' => '14px'
          },
          'inlineLinks' => new List<Object>()
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => '1. Probation Period: You will serve a probation period of 6 months from your date of joining, subject to satisfactory performance review.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'padding-left' => '16px'
          },
          'inlineLinks' => new List<Object>()
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => '2. Notice Period: Either party may terminate employment by providing 30 days written notice or payment in lieu thereof.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'padding-left' => '16px'
          },
          'inlineLinks' => new List<Object>()
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => '3. Confidentiality: You agree to maintain strict confidentiality of all proprietary information, trade secrets, and business data during and after your employment.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'padding-left' => '16px'
          },
          'inlineLinks' => new List<Object>()
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => '4. Non-Compete: During employment and 12 months thereafter, you agree not to engage in activities that directly compete with Acme Corp.\'s business interests.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'padding-left' => '16px'
          },
          'inlineLinks' => new List<Object>()
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => '5. Background Verification: This offer is contingent upon successful completion of background and reference checks prior to your joining date.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8',
            'padding-left' => '16px'
          },
          'inlineLinks' => new List<Object>()
        }
      }
    };

    Map<String, Object> signatureSection = new Map<String, Object>{
      'type' => 'section',
      'style' => new Map<String, Object>{ 'padding' => '20px 0px 0px 0px' },
      'children' => new List<Object>{
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'We are excited to welcome you aboard! To formally accept this offer, please sign and return a copy by [Date of Joining]. Upon acceptance, you will be required to complete the Employment Agreement and Non-Disclosure Agreement (NDA).',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'line-height' => '1.8'
          },
          'inlineLinks' => new List<Object>()
        },
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'For any queries, please contact {{Contact.Owner.Name}} at hr@acmecorp.com.',
          'style' => new Map<String, Object>{
            'font-size' => '12px',
            'margin-top' => '8px'
          },
          'inlineLinks' => new List<Object>()
        },
        new Map<String, Object>{
          'type' => 'table',
          'style' => new Map<String, Object>{ 'width' => '100%' },
          'children' => new List<Object>{
            new Map<String, Object>{
              'type' => 'row',
              'children' => new List<Object>{
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => '{{Contact.Owner.Name}}\n\n[Date of Joining]\n\nDirector,\nAcme Corp.',
                  'style' => new Map<String, Object>{
                    'padding' => '12px',
                    'vertical-align' => 'top',
                    'line-height' => '2',
                    'font-size' => '12px',
                    'width' => '50%'
                  }
                },
                new Map<String, Object>{
                  'type' => 'cell',
                  'value' => 'Accepted by:\n\n_________________________\n{{Contact.FirstName}} {{Contact.LastName}}\n\nDate: ______________________',
                  'style' => new Map<String, Object>{
                    'padding' => '12px',
                    'vertical-align' => 'top',
                    'line-height' => '2',
                    'font-size' => '12px',
                    'width' => '50%'
                  }
                }
              }
            }
          }
        }
      }
    };

    Map<String, Object> footerSection = new Map<String, Object>{
      'type' => 'section',
      'style' => new Map<String, Object>{
        'background-color' => '#0176D3',
        'padding' => '14px 0px'
      },
      'children' => new List<Object>{
        new Map<String, Object>{
          'type' => 'paragraph',
          'value' => 'Acme Corp. Private Limited',
          'style' => new Map<String, Object>{
            'color' => '#FFFFFF',
            'font-size' => '12px',
            'font-weight' => 'bold',
            'text-align' => 'center'
          },
          'inlineLinks' => new List<Object>()
        }
      }
    };

    Map<String, Object> template = new Map<String, Object>{
      'dataSource' => new Map<String, Object>{
        'primaryObject' => 'Contact',
        'primaryTag' => 'Contact',
        'primaryFields' => new List<Object>{
          'FirstName',
          'LastName',
          'Email',
          'MailingStreet',
          'MailingCity',
          'MailingCountry',
          'CreatedDate',
          'Owner.Name'
        },
        'relatedSources' => new List<Object>()
      },
      'nodes' => new List<Object>{
        headerSection,
        addressSection,
        bodySection,
        ctcHeadingSection,
        compensationTableSection,
        deductionsSection,
        disclaimerSection,
        termsSection,
        signatureSection,
        footerSection
      }
    };

    return JSON.serialize(template);
  }

  // TODO: remove before release
  private static void debugLog(String step, Exception e) {
    try {
      String detail =
        step +
        '\n\nMessage: ' +
        e.getMessage() +
        '\n\nStack Trace:\n' +
        e.getStackTraceString();
      insert as system new Contact(
        LastName = step.length() > 80 ? step.substring(0, 80) : step,
        Description = detail.length() > 32000
          ? detail.substring(0, 32000)
          : detail
      );
    } catch (Exception ignored) {
    }
  }

  // Seeded on fresh install only. All DML uses as system and all SOQL uses
  // WITH SYSTEM_MODE because this runs before any permission sets are assigned.
  public static void initializeDemoTemplates() {
    // Step 1: insert Template__c records; Salesforce populates .Id in-place.
    Map<String, Template__c> templateByKey = new Map<String, Template__c>{
      'Default_Template' => new Template__c(
        TemplateKey__c = 'Default_Template',
        Label__c = 'Default Template',
        TemplateType__c = 'Account',
        Category__c = 'Others',
        Description__c = 'Default template for Account object',
        IsActive__c = false,
        IsSystem__c = false,
        IsLocked__c = false
      ),
      'Invoice_Template' => new Template__c(
        TemplateKey__c = 'Invoice_Template',
        Label__c = 'Invoice Template',
        TemplateType__c = 'Opportunity',
        Category__c = 'Invoice',
        Description__c = 'Invoice template for Opportunity object',
        IsActive__c = false,
        IsSystem__c = false,
        IsLocked__c = false
      ),
      'General_Service_Agreement' => new Template__c(
        TemplateKey__c = 'General_Service_Agreement',
        Label__c = 'General Service Agreement',
        TemplateType__c = 'Contract',
        Category__c = 'Contract',
        Description__c = 'General service agreement template for Contract object',
        IsActive__c = false,
        IsSystem__c = false,
        IsLocked__c = false
      ),
      'Enterprise_Quote_Template' => new Template__c(
        TemplateKey__c = 'Enterprise_Quote_Template',
        Label__c = 'Enterprise Quote Template',
        TemplateType__c = 'Quote',
        Category__c = 'Quote',
        Description__c = 'Enterprise quote template for Quote object',
        IsActive__c = false,
        IsSystem__c = false,
        IsLocked__c = false
      ),
      'Offer_Letter_Template' => new Template__c(
        TemplateKey__c = 'Offer_Letter_Template',
        Label__c = 'Offer Letter Template',
        TemplateType__c = 'Contact',
        Category__c = 'Offer Letter',
        Description__c = 'Offer letter template for employment/job offer',
        IsActive__c = false,
        IsSystem__c = false,
        IsLocked__c = false
      )
    };
    try {
      insert as system templateByKey.values();
    } catch (Exception e) {
      debugLog('Step1_InsertTemplates', e);
      throw e;
    }

    // Pre-process each template JSON: strip dataSource (goes to TemplateDataSource__c)
    // and store the remainder — including nodes with their inline values — in
    // TemplateStructure__c. ContentVersion is intentionally skipped: the post-install
    // Queueable runs as a restricted system user that lacks ContentVersion access.
    // Nodes retain their 'value' keys so the builder injects them without a content file.
    Map<String, String> rawJson = new Map<String, String>{
      'Default_Template' => getDemoDefaultTemplateJson(),
      'Invoice_Template' => getDemoInvoiceTemplateJson(),
      'General_Service_Agreement' => getDemoGeneralServiceAgreementTemplateJson(),
      'Enterprise_Quote_Template' => getDemoEnterpriseQuoteTemplateJson(),
      'Offer_Letter_Template' => getDemoOfferLetterTemplateJson()
    };

    Map<String, String> structureByKey = new Map<String, String>();
    Map<String, Map<String, Object>> dataSourceByKey = new Map<String, Map<String, Object>>();

    try {
      for (String key : rawJson.keySet()) {
        Map<String, Object> tpl = (Map<String, Object>) JSON.deserializeUntyped(
          rawJson.get(key)
        );
        Map<String, Object> ds = new Map<String, Object>();
        if (tpl.containsKey('dataSource')) {
          ds = (Map<String, Object>) tpl.get('dataSource');
          tpl.remove('dataSource');
        }
        dataSourceByKey.put(key, ds);
        structureByKey.put(key, JSON.serialize(tpl));
      }
    } catch (Exception e) {
      debugLog('Step1b_ProcessJson', e);
      throw e;
    }

    // Step 3: insert TemplateVersion__c records; .Id populated in-place.
    // ContentDocumentId__c is intentionally omitted — nodes carry inline values.
    Map<String, TemplateVersion__c> versionByKey = new Map<String, TemplateVersion__c>();
    for (String key : templateByKey.keySet()) {
      versionByKey.put(
        key,
        new TemplateVersion__c(
          Template__c = templateByKey.get(key).Id,
          TemplateStructure__c = structureByKey.get(key),
          IsActive__c = false,
          Description__c = 'Demo template',
          EnvironmentTag__c = 'DEMO'
        )
      );
    }
    try {
      insert as system versionByKey.values();
    } catch (Exception e) {
      debugLog('Step3_InsertTemplateVersions', e);
      throw e;
    }

    // Step 4: insert TemplateDataSource__c records.
    List<TemplateDataSource__c> tdsRecords = new List<TemplateDataSource__c>();
    for (String key : versionByKey.keySet()) {
      Id versionId = versionByKey.get(key).Id;
      Map<String, Object> ds = dataSourceByKey.get(key);
      String primaryObject = demoTrimmed(ds.get('primaryObject'));
      if (String.isBlank(primaryObject)) {
        continue;
      }
      String primaryTag = demoTrimmed(ds.get('primaryTag'));
      String primaryAlias = String.isNotBlank(primaryTag)
        ? primaryTag
        : primaryObject;
      tdsRecords.add(
        new TemplateDataSource__c(
          TemplateVersion__c = versionId,
          Alias__c = demoTruncate(primaryAlias, 80),
          Role__c = 'Primary',
          PrimaryObject__c = primaryObject,
          Fields__c = demoJoinFields(ds.get('primaryFields')),
          ExecutionOrder__c = 1,
          IsActive__c = true
        )
      );
      List<Object> related = (List<Object>) ds.get('relatedSources');
      if (related == null) {
        related = new List<Object>();
      }
      Integer execOrder = 2;
      for (Object relObj : related) {
        Map<String, Object> rel = (Map<String, Object>) relObj;
        if (rel == null) {
          continue;
        }
        String relName = demoTrimmed(rel.get('relationshipName'));
        String role = demoTrimmed(rel.get('role'));
        if (String.isBlank(role)) {
          role = String.isNotBlank(relName) ? 'ChildQuery' : 'ParentLookup';
        }
        if (
          (role == 'ChildQuery' || role == 'ParentLookup') &&
          String.isBlank(relName)
        ) {
          continue;
        }
        String childObject = demoTrimmed(rel.get('childObject'));
        if (String.isBlank(childObject)) {
          childObject = relName;
        }
        if (String.isBlank(childObject)) {
          continue;
        }
        String relTag = demoTrimmed(rel.get('tag'));
        String relLabel = demoTrimmed(rel.get('label'));
        String relAlias = String.isNotBlank(relTag)
          ? relTag
          : String.isNotBlank(relLabel)
              ? relLabel
              : String.isNotBlank(relName) ? relName : childObject;
        tdsRecords.add(
          new TemplateDataSource__c(
            TemplateVersion__c = versionId,
            Alias__c = demoTruncate(relAlias, 80),
            Role__c = role,
            PrimaryObject__c = childObject,
            Fields__c = demoJoinFields(rel.get('fields')),
            RelationshipName__c = String.isNotBlank(relName)
              ? demoTruncate(relName, 80)
              : null,
            ExecutionOrder__c = execOrder++,
            IsActive__c = true
          )
        );
      }
    }
    if (!tdsRecords.isEmpty()) {
      try {
        insert as system tdsRecords;
      } catch (Exception e) {
        debugLog('Step4_InsertDataSources', e);
        throw e;
      }
    }
  }

  private static Integer extractDemoContent(
    List<Object> nodes,
    Map<String, Object> contentMap,
    Integer counter
  ) {
    if (nodes == null) {
      return counter;
    }
    for (Object nodeObj : nodes) {
      Map<String, Object> node = (Map<String, Object>) nodeObj;
      if (node.containsKey('value')) {
        String ref = 'content-' + counter;
        contentMap.put(ref, node.get('value'));
        node.put('contentRef', ref);
        node.remove('value');
        counter++;
      }
      if (node.containsKey('children')) {
        counter = extractDemoContent(
          (List<Object>) node.get('children'),
          contentMap,
          counter
        );
      }
    }
    return counter;
  }

  private static String demoTrimmed(Object value) {
    if (value == null) {
      return '';
    }
    String s = String.valueOf(value);
    return String.isBlank(s) ? '' : s.trim();
  }

  private static String demoTruncate(String s, Integer maxLen) {
    return (s == null || s.length() <= maxLen) ? s : s.substring(0, maxLen);
  }

  private static String demoJoinFields(Object fieldsObj) {
    if (fieldsObj == null) {
      return '';
    }
    List<Object> raw = (List<Object>) fieldsObj;
    List<String> paths = new List<String>();
    for (Object f : raw) {
      String path;
      if (f instanceof String) {
        path = demoTrimmed(f);
      } else {
        path = demoTrimmed(((Map<String, Object>) f).get('path'));
      }
      if (String.isNotBlank(path) && !paths.contains(path)) {
        paths.add(path);
      }
    }
    return String.join(paths, ',');
  }
}